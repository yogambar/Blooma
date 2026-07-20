//
//  DataControllerBacking.swift
//  prenatalPregnancy
//

import Foundation

protocol DataControllerBacking: AnyObject {
    var userProfile: UserProfile { get set }
    var currentUserId: String? { get set }

    /// True only after a successful loadProfileFromFirestore() call.
    /// Guards saveProfileToFirestore() so a blank placeholder profile
    /// can never overwrite real Firestore data (race-condition fix).
    var isProfileLoaded: Bool { get set }

    func notifyProgressChanged()

    /// Saves the full UserProfile to Firestore.
    /// No-op until isProfileLoaded is true.
    func saveProfileToFirestore()

    /// Saves ONLY the pregnancy-progress fields (week, gestationalDay,
    /// trimester) that the midnight refresh computed. This avoids the
    /// race where refreshPregnancyProgressIfNeeded fires before
    /// loadProfileFromFirestore completes and would wipe identity fields.
    func savePregnancyProgressFieldsToFirestore(week: Int, gestationalDay: Int, trimester: Trimester)

    func updateActivityLevelFromProgressIfNeeded(referenceDate: Date)
    func appendRotationHistory(activityId: String, date: Date)
    func loadProgressFromFirestore(completion: @escaping () -> Void)
    func refreshProgressIndexesAfterProfileUpdate()
    func invalidateTodayRoutine()

    /// Creates a Firebase Auth account, sends a verification email, and writes the Firestore document.
    func registerWithEmail(name: String, email: String, password: String, completion: @escaping (Result<UserProfile, Error>) -> Void)

    /// Persists the last completed onboarding step index to Firestore (fire-and-forget).
    func saveOnboardingStep(_ step: Int)

    /// Marks onboarding as fully completed in Firestore and UserDefaults.
    func markOnboardingCompleted()
}
