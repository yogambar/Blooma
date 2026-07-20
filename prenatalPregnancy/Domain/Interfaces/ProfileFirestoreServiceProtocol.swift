//
//  ProfileFirestoreServiceProtocol.swift
//  prenatalPregnancy
//

import Foundation

protocol ProfileFirestoreServiceProtocol: AnyObject {
    func saveProfileToFirestore(userId: String, profile: UserProfile)
    func createUserDocumentIfNeeded(userId: String, profile: UserProfile, completion: @escaping () -> Void)
    func onboardingCompleted(userId: String, completion: @escaping (Bool?) -> Void)
    func markOnboardingCompleted(userId: String)
    func loadProfileFromFirestore(userId: String, completion: @escaping (UserProfile?) -> Void)
    func loadAppContent(id: String) -> AppContent?
    func dateValue(from value: Any?) -> Date?

    // Auth provider conflict detection
    func saveAuthProvider(_ provider: LoginType, userId: String)
    func fetchAuthProvider(for email: String, completion: @escaping (LoginType?) -> Void)

    // Onboarding step persistence
    func saveOnboardingProgress(step: Int, userId: String)
    func loadOnboardingStep(userId: String, completion: @escaping (Int) -> Void)
}
