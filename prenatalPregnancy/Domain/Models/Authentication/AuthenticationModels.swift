//
//  AuthenticationModels.swift
//  prenatalPregnancy
//

import Foundation
import UIKit

// MARK: - Authentication Provider

enum LoginType: String, Codable {
    case email
    case google
    case apple
}

// MARK: - Authentication Status

enum AuthenticationStatus {
    case unauthenticated
    case authenticated
}

// MARK: - Onboarding State

enum OnboardingState {
    case notStarted
    case inProgress(step: Int)
    case completed
}

// MARK: - Auth State (used by sign-in callbacks to indicate new vs returning user)

enum AuthState {
    case newUser
    case existingUser
}

// MARK: - Login Credentials

struct LoginCredentials {
    var username: String?
    var email: String?
    var password: String
}

// MARK: - Registration Credentials

struct RegistrationCredentials {
    let fullName: String
    let email: String
    let password: String
}

// MARK: - Auth Session

struct AuthSession {
    let uid: String
    let email: String?
    let fullName: String?
    let provider: LoginType
    let emailVerified: Bool
    let onboardingCompleted: Bool
    let currentOnboardingStep: Int
    let createdAt: Date?
    let lastLoginAt: Date?
}

// MARK: - Authentication Routing

enum AuthRoute {
    case login
    case onboarding(step: Int)
    case home
}

// MARK: - Login Errors

enum LoginError: LocalizedError {
    case invalidCredentials
    case userNotFound
    case wrongPassword
    case emailNotVerified
    case accountDisabled
    case networkError
    case unknown

    var errorDescription: String? {
        switch self {
        case .invalidCredentials:
            return "Invalid email or password."
        case .userNotFound:
            return "No account found with this email."
        case .wrongPassword:
            return "Incorrect password."
        case .emailNotVerified:
            return "Please verify your email before continuing."
        case .accountDisabled:
            return "This account has been disabled."
        case .networkError:
            return "Network connection unavailable."
        case .unknown:
            return "Something went wrong."
        }
    }
}

// MARK: - Registration Errors

enum RegistrationError: LocalizedError {
    case emailAlreadyExists
    case weakPassword
    case invalidEmail
    case accountExistsWithGoogle
    case accountExistsWithApple
    case unknown

    var errorDescription: String? {
        switch self {
        case .emailAlreadyExists:
            return "An account already exists with this email."
        case .weakPassword:
            return "Password does not meet security requirements."
        case .invalidEmail:
            return "Please enter a valid email address."
        case .accountExistsWithGoogle:
            return "This email is already registered using Google Sign-In. Please continue with Google."
        case .accountExistsWithApple:
            return "This email is already registered using Sign In with Apple. Please continue with Apple."
        case .unknown:
            return "Something went wrong."
        }
    }
}

// MARK: - Account Provider Conflict

enum AccountProviderConflict: LocalizedError {
    case useGoogle(email: String)
    case useApple(email: String)
    case useEmailPassword(email: String)

    var errorDescription: String? {
        switch self {
        case .useGoogle(let email):
            return "'\(email)' is already registered using Google Sign-In. Please continue with Google."
        case .useApple(let email):
            return "'\(email)' is already registered using Sign In with Apple. Please continue with Apple."
        case .useEmailPassword(let email):
            return "'\(email)' is already registered with email and password. Please sign in with your password."
        }
    }
}
