//
//  AuthViewModel.swift
//  prenatalPregnancy
//

import Foundation
import FirebaseAuth
import FirebaseCore
import GoogleSignIn
import FirebaseFirestore
import UIKit

final class AuthViewModel: AuthServiceProtocol {
    private let db: Firestore
    private let profileFirestore: ProfileFirestoreServiceProtocol
    private let dateService: DateServiceProtocol
    private weak var backing: DataControllerBacking?

    init(
        db: Firestore,
        profileFirestore: ProfileFirestoreServiceProtocol,
        dateService: DateServiceProtocol,
        backing: DataControllerBacking?
    ) {
        self.db = db
        self.profileFirestore = profileFirestore
        self.dateService = dateService
        self.backing = backing
    }

    func attach(backing: DataControllerBacking) {
        self.backing = backing
    }

    func signInWithGoogle(
        from viewController: UIViewController,
        completion: @escaping (Result<UserProfile, Error>, AuthState) -> Void
    ) {
        guard let clientID = FirebaseApp.app()?.options.clientID else {
            completion(.failure(NSError(domain: "GoogleAuth", code: -1)), .existingUser)
            return
        }
        let config = GIDConfiguration(clientID: clientID)
        GIDSignIn.sharedInstance.configuration = config
        GIDSignIn.sharedInstance.signIn(withPresenting: viewController) { result, error in
            if let error = error {
                completion(.failure(error), .existingUser)
                return
            }
            guard let user = result?.user,
                  let idToken = user.idToken?.tokenString else {
                completion(.failure(NSError(domain: "GoogleAuth", code: -2)), .existingUser)
                return
            }
            let credential = GoogleAuthProvider.credential(
                withIDToken: idToken,
                accessToken: user.accessToken.tokenString
            )
            Auth.auth().signIn(with: credential) { [weak self] authResult, error in
                guard let self else { return }
                if let error = error {
                    completion(.failure(error), .existingUser)
                    return
                }
                guard let firebaseUser = authResult?.user else {
                    let error = NSError(
                        domain: "FirebaseAuth",
                        code: -3,
                        userInfo: [NSLocalizedDescriptionKey: "User not found after login"]
                    )
                    completion(.failure(error), .existingUser)
                    return
                }
                let email = firebaseUser.email?.lowercased() ?? ""
                let userId = firebaseUser.uid

                // Provider conflict check: if account already exists with a different provider, block it.
                self.profileFirestore.fetchAuthProvider(for: email) { [weak self] existingProvider in
                    guard let self else { return }

                    if let existing = existingProvider, existing != .google {
                        // Account registered with a different provider — conflict
                        try? Auth.auth().signOut()
                        let conflict = AccountProviderConflict.useEmailPassword(email: email)
                        DispatchQueue.main.async {
                            completion(.failure(conflict), .existingUser)
                        }
                        return
                    }

                    self.backing?.currentUserId = userId
                    let fallbackProfile = self.createUserProfile(from: firebaseUser, provider: .google)
                    self.profileFirestore.onboardingCompleted(userId: userId) { completionFlag in
                        DispatchQueue.main.async {
                            UserDefaults.standard.set(true, forKey: "isLoggedIn")
                            UserDefaults.standard.set("google", forKey: "loginType")
                            UserDefaults.standard.set(userId, forKey: "userId")

                            if let completionFlag {
                                self.profileFirestore.loadProfileFromFirestore(userId: userId) { profile in
                                    let restoredProfile = profile ?? fallbackProfile
                                    DispatchQueue.main.async {
                                        self.backing?.userProfile = restoredProfile
                                        self.backing?.isProfileLoaded = true

                                        if completionFlag {
                                            self.backing?.loadProgressFromFirestore {
                                                completion(.success(restoredProfile), .existingUser)
                                            }
                                        } else {
                                            completion(.success(restoredProfile), .newUser)
                                        }
                                    }
                                }
                            } else {
                                // Brand new Google user — persist authProvider
                                self.backing?.userProfile = fallbackProfile
                                self.profileFirestore.createUserDocumentIfNeeded(userId: userId, profile: fallbackProfile) {
                                    self.profileFirestore.saveAuthProvider(.google, userId: userId)
                                    DispatchQueue.main.async {
                                        self.backing?.isProfileLoaded = true
                                        completion(.success(fallbackProfile), .newUser)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }


    func logout() {
        do {
            try Auth.auth().signOut()
        } catch {
            print("Logout error:", error)
        }
        // Setting currentUserId to nil triggers the DataController.didSet which
        // stops the listener and clears all progress + routine state.
        backing?.currentUserId = nil
        UserDefaults.standard.set(false, forKey: "isLoggedIn")
        UserDefaults.standard.removeObject(forKey: "loginType")
        UserDefaults.standard.removeObject(forKey: "userId")
    }

    func checkUserExists(username: String, completion: @escaping (Bool, [String: Any]?) -> Void) {
        fetchUserDocument(field: "userName", identifier: username.lowercased()) { doc in
            guard let doc else {
                completion(false, nil)
                return
            }
            completion(true, self.normalizedUserDocumentData(from: doc.data()))
        }
    }

    func loginWithUsername(
        credentials: LoginCredentials,
        completion: @escaping (Result<UserProfile, Error>, AuthState) -> Void
    ) {
        let identifier: String
        let field: String
        if let email = credentials.email, !email.isEmpty {
            identifier = email.lowercased()
            field = "email"
        } else if let username = credentials.username, !username.isEmpty {
            identifier = username.lowercased()
            field = "userName"
        } else {
            completion(.failure(LoginError.unknown), .existingUser)
            return
        }

        // First, look up the Firestore document to get the email and check for provider conflicts.
        fetchUserDocument(field: field, identifier: identifier) { [weak self] doc in
            guard let self else { return }
            guard let doc else {
                DispatchQueue.main.async {
                    completion(.failure(LoginError.userNotFound), .existingUser)
                }
                return
            }

            let rawData = doc.data()
            let data = self.normalizedUserDocumentData(from: rawData)

            // Provider conflict check
            let existingProvider = LoginType(rawValue: rawData["authProvider"] as? String ?? "email") ?? .email
            let resolvedEmail = (data["email"] as? String ?? identifier).lowercased()
            if existingProvider == .google {
                DispatchQueue.main.async {
                    completion(.failure(AccountProviderConflict.useGoogle(email: resolvedEmail)), .existingUser)
                }
                return
            }
            if existingProvider == .apple {
                DispatchQueue.main.async {
                    completion(.failure(AccountProviderConflict.useApple(email: resolvedEmail)), .existingUser)
                }
                return
            }

            // Sign in via Firebase Auth (handles both new Firebase Auth accounts and
            // legacy accounts — Firebase Auth will reject wrong passwords cleanly).
            let password = credentials.password
            guard !password.isEmpty else {
                DispatchQueue.main.async {
                    completion(.failure(LoginError.invalidCredentials), .existingUser)
                }
                return
            }

            Auth.auth().signIn(withEmail: resolvedEmail, password: password) { [weak self] authResult, error in
                guard let self else { return }

                if let error = error {
                    let mapped: Error
                    let code = (error as NSError).code
                    switch AuthErrorCode(rawValue: code) {
                    case .wrongPassword, .invalidCredential:
                        mapped = LoginError.wrongPassword
                    case .userNotFound, .userDisabled:
                        mapped = LoginError.userNotFound
                    default:
                        mapped = error
                    }
                    DispatchQueue.main.async {
                        completion(.failure(mapped), .existingUser)
                    }
                    return
                }

                let userId = authResult?.user.uid ?? doc.documentID
                self.backing?.currentUserId = userId
                UserDefaults.standard.set(userId, forKey: "userId")
                UserDefaults.standard.set(true, forKey: "isLoggedIn")
                UserDefaults.standard.set("email", forKey: "loginType")

                let profile = UserProfile(
                    userId: UUID(uuidString: userId) ?? UUID(),
                    profileImageData: nil,
                    name: data["name"] as? String ?? "",
                    email: resolvedEmail,
                    userName: identifier,
                    password: "",   // never reconstruct from Firestore
                    age: data["age"] as? Int ?? 0,
                    lmpDate: self.profileFirestore.dateValue(from: data["lmpDate"]),
                    eddDate: self.profileFirestore.dateValue(from: data["eddDate"]),
                    gestationalWeek: data["week"] as? Int ?? 1,
                    gestationalDay: data["gestationalDay"] as? Int ?? 0,
                    trimester: Trimester(rawValue: data["trimester"] as? Int ?? 1) ?? .first,
                    medicalConditions: [],
                    activityLevel: ActivityLevel(rawValue: data["activityLevel"] as? String ?? "low") ?? .low,
                    hasAppleWatch: data["hasAppleWatch"] as? Bool ?? false,
                    authProvider: .email,
                    onboardingCompleted: rawData["onboardingCompleted"] as? Bool ?? false,
                    onboardingStep: rawData["onboardingStep"] as? Int ?? -1
                ).normalizedPregnancyProgress(calendar: self.dateService.istCalendar)
                self.backing?.userProfile = profile
                self.backing?.refreshProgressIndexesAfterProfileUpdate()
                self.backing?.loadProgressFromFirestore {
                    DispatchQueue.main.async {
                        completion(.success(profile), .existingUser)
                    }
                }
            }
        }
    }


    // MARK: - Email Registration

    /// Creates a Firebase Auth account, sends a verification email, writes the
    /// Firestore user document, and bootstraps the DataController backing.
    func registerWithEmail(
        name: String,
        email: String,
        password: String,
        completion: @escaping (Result<UserProfile, Error>) -> Void
    ) {
        let lowercasedEmail = email.lowercased()

        // 1. Provider conflict check — block if email already exists with Google/Apple
        profileFirestore.fetchAuthProvider(for: lowercasedEmail) { [weak self] existingProvider in
            guard let self else { return }

            if let existing = existingProvider {
                let conflict: AccountProviderConflict
                switch existing {
                case .google: conflict = .useGoogle(email: lowercasedEmail)
                case .apple:  conflict = .useApple(email: lowercasedEmail)
                case .email:
                    // Account already exists with email — surface as a login error
                    DispatchQueue.main.async {
                        completion(.failure(RegistrationError.emailAlreadyExists))
                    }
                    return
                }
                DispatchQueue.main.async { completion(.failure(conflict)) }
                return
            }

            // 2. Create the Firebase Auth account
            Auth.auth().createUser(withEmail: lowercasedEmail, password: password) { [weak self] result, error in
                guard let self else { return }

                if let error = error {
                    DispatchQueue.main.async { completion(.failure(error)) }
                    return
                }

                guard let firebaseUser = result?.user else {
                    DispatchQueue.main.async {
                        completion(.failure(RegistrationError.unknown))
                    }
                    return
                }

                // 3. Send email verification (fire-and-forget — don't block signup on it)
                firebaseUser.sendEmailVerification { error in
                    if let error = error {
                        print("[AuthViewModel] Email verification send failed: \(error.localizedDescription)")
                    } else {
                        print("[AuthViewModel] Verification email sent to \(lowercasedEmail)")
                    }
                }

                let userId = firebaseUser.uid
                let profile = UserProfile(
                    userId: UUID(uuidString: userId) ?? UUID(),
                    profileImageData: nil,
                    name: name,
                    email: lowercasedEmail,
                    userName: lowercasedEmail,
                    password: "",           // never stored in plain text after Firebase Auth
                    age: 0,
                    lmpDate: nil,
                    eddDate: nil,
                    gestationalWeek: 1,
                    gestationalDay: 0,
                    trimester: .first,
                    medicalConditions: [],
                    activityLevel: .low,
                    hasAppleWatch: false,
                    authProvider: .email,
                    onboardingCompleted: false,
                    onboardingStep: -1
                )

                // 4. Write Firestore document under the real Firebase UID
                self.profileFirestore.createUserDocumentIfNeeded(userId: userId, profile: profile) {
                    self.profileFirestore.saveAuthProvider(.email, userId: userId)

                    // 5. Bootstrap the controller backing
                    self.backing?.currentUserId = userId
                    self.backing?.userProfile = profile
                    self.backing?.isProfileLoaded = true

                    UserDefaults.standard.set(true, forKey: "isLoggedIn")
                    UserDefaults.standard.set("email", forKey: "loginType")
                    UserDefaults.standard.set(userId, forKey: "userId")

                    DispatchQueue.main.async {
                        completion(.success(profile))
                    }
                }
            }
        }
    }

    private func createUserProfile(from user: User, provider: LoginType = .google) -> UserProfile {
        UserProfile(
            userId: UUID(),
            profileImageData: nil,
            name: user.displayName ?? "",
            email: user.email?.lowercased(),
            userName: (user.email ?? "").lowercased(),
            password: "",
            age: 0,
            lmpDate: nil,
            eddDate: nil,
            gestationalWeek: 1,
            gestationalDay: 0,
            trimester: .first,
            medicalConditions: [],
            activityLevel: .low,
            hasAppleWatch: false,
            authProvider: provider,
            onboardingCompleted: false,
            onboardingStep: -1
        )
    }

    // NEW: Support both legacy top-level auth fields and the current
    // `userDetails.*` Firestore schema used by the app.
    private func normalizedUserDocumentData(from rawData: [String: Any]) -> [String: Any] {
        (rawData["userDetails"] as? [String: Any]) ?? rawData
    }

    // NEW: Username/email login was only checking top-level Firestore fields,
    // so accounts saved under `userDetails.userName` / `userDetails.email`
    // were incorrectly reported as missing.
    private func fetchUserDocument(
        field: String,
        identifier: String,
        completion: @escaping (QueryDocumentSnapshot?) -> Void
    ) {
        let candidateFields = [field, "userDetails.\(field)"]
        fetchUserDocument(in: candidateFields, identifier: identifier, index: 0, completion: completion)
    }

    private func fetchUserDocument(
        in candidateFields: [String],
        identifier: String,
        index: Int,
        completion: @escaping (QueryDocumentSnapshot?) -> Void
    ) {
        guard candidateFields.indices.contains(index) else {
            completion(nil)
            return
        }
        db.collection("users")
            .whereField(candidateFields[index], isEqualTo: identifier)
            .getDocuments { [weak self] snapshot, error in
                if let error = error {
                    print("User lookup error:", error)
                    completion(nil)
                    return
                }
                if let doc = snapshot?.documents.first {
                    completion(doc)
                    return
                }
                self?.fetchUserDocument(
                    in: candidateFields,
                    identifier: identifier,
                    index: index + 1,
                    completion: completion
                )
            }
    }
}
