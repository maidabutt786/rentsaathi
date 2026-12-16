import { createContext, useCallback, useContext, useEffect, useMemo, useState } from "react";
import {
  createUserWithEmailAndPassword,
  getIdTokenResult,
  onAuthStateChanged,
  sendEmailVerification,
  sendPasswordResetEmail,
  signInWithEmailAndPassword,
  signOut,
  updateProfile as updateAuthProfile,
} from "firebase/auth";
import { doc, getDoc, serverTimestamp, setDoc, updateDoc } from "firebase/firestore";

import { auth, db, demoMode } from "../lib/firebase.js";
import { DEMO_CREDENTIALS } from "../lib/constants.js";
import { demoUsers } from "../data/demoListings.js";

const AuthContext = createContext({
  user: null,
  profile: null,
  loading: false,
  role: null,
  isAdmin: false,
  emailVerified: false,
  isAuthenticated: false,
  signup: async () => {},
  login: async () => {},
  logout: async () => {},
  resetPassword: async () => {},
  resendVerification: async () => {},
  updateUserProfile: async () => {},
  refreshProfile: async () => {},
});

const FRIENDLY_ERRORS = {
  "auth/invalid-credential": "Email or password is incorrect.",
  "auth/invalid-login-credentials": "Email or password is incorrect.",
  "auth/user-not-found": "Email or password is incorrect.",
  "auth/wrong-password": "Email or password is incorrect.",
  "auth/invalid-email": "Please enter a valid email address.",
  "auth/missing-email": "Enter your email address.",
  "auth/missing-password": "Enter your password.",
  "auth/email-already-in-use": "An account with this email already exists. Try logging in instead.",
  "auth/weak-password": "Use a stronger password: at least 8 characters with upper case, lower case, a number and a special character.",
  "auth/too-many-requests": "Too many attempts. Please wait a few minutes and try again.",
  "auth/network-request-failed": "Network problem. Check your connection and try again.",
  "auth/operation-not-allowed": "Email/password sign-in is not enabled in Firebase yet.",
  "auth/user-disabled": "This account has been disabled. Contact support if you think this is a mistake.",
  "auth/requires-recent-login": "Please log in again to continue.",
  "auth/popup-closed-by-user": "The sign-in window was closed. Try again.",
  "auth/cancelled-popup-request": "The sign-in window was cancelled. Try again.",
  "auth/credential-already-in-use": "This email is already linked to another account.",
  "auth/provider-already-linked": "This account is already linked.",
  "auth/quota-exceeded": "Too many requests right now. Please try again later.",
  "auth/unverified-email": "Please verify your email address first. Check your inbox for the link.",
  "auth/internal-error": "Something went wrong on our side. Please try again.",
  "auth/expired-action-code": "This link has expired. Request a new one.",
  "auth/invalid-action-code": "This link is invalid or already used. Request a new one.",
  "auth/user-token-expired": "Your session expired. Please log in again.",
  "auth/null-user": "Your session expired. Please log in again.",
  "auth/account-exists-with-different-credential": "This email is already used with a different sign-in method.",
  "auth/argument-error": "The sign-in request was malformed. Please try again.",
  "auth/app-deleted": "The app configuration is unavailable. Contact the RentSaathi team.",
  "auth/unauthorized-domain": "This domain is not authorised in Firebase Authentication.",
  "auth/unsupported-persistence-type": "Your browser blocked secure sign-in storage. Try a normal (not private) window.",
  "auth/web-storage-unsupported": "Your browser blocked storage. Enable cookies or try another browser.",
  "auth/multi-factor-auth-required": "This account needs a second sign-in step that the website does not support yet.",
  "auth/second-factor-already-in-use": "That second factor is already enrolled.",
  "auth/invalid-verification-code": "The verification code is not correct.",
  "auth/invalid-verification-id": "The verification session expired. Start again.",
  "auth/missing-verification-code": "Enter the verification code.",
  "auth/missing-verification-id": "The verification session expired. Start again.",
  "auth/code-expired": "The code expired. Request a new one.",
  "auth/email-change-needs-verification": "Check your new inbox to confirm the email change.",
  "auth/tenant-id-mismatch": "This account belongs to a different organisation.",
  "auth/claims-too-large": "The account profile is too large to save. Contact the RentSaathi team.",
};

export function friendlyAuthError(error) {
  return FRIENDLY_ERRORS[error?.code] || error?.message || "Something went wrong. Please try again.";
}

const DEMO_SESSION_KEY = "rentsaathi.demoSession";

function demoProfileForEmail(email) {
  const account = DEMO_CREDENTIALS.find((item) => item.email === email.toLowerCase());
  if (!account) return null;
  return demoUsers.find((user) => user.email === email.toLowerCase()) || null;
}

export function AuthProvider({ children }) {
  const [user, setUser] = useState(null);
  const [profile, setProfile] = useState(null);
  const [claims, setClaims] = useState({});
  const [emailVerified, setEmailVerified] = useState(false);
  const [loading, setLoading] = useState(true);

  const loadProfile = useCallback(async (firebaseUser) => {
    if (!firebaseUser) {
      setProfile(null);
      setClaims({});
      setEmailVerified(false);
      return null;
    }
    setEmailVerified(Boolean(firebaseUser.emailVerified));
    try {
      const token = await getIdTokenResult(firebaseUser, true);
      setClaims(token.claims || {});
    } catch (error) {
      console.warn("[rentsaathi] Could not read custom claims", error);
      setClaims({});
    }
    const snapshot = await getDoc(doc(db, "users", firebaseUser.uid));
    if (!snapshot.exists()) {
      setProfile(null);
      return null;
    }
    const data = { uid: firebaseUser.uid, ...snapshot.data() };
    setProfile(data);
    return data;
  }, []);

  useEffect(() => {
    if (demoMode) {
      const stored = typeof localStorage !== "undefined" ? localStorage.getItem(DEMO_SESSION_KEY) : null;
      if (stored) {
        try {
          const parsed = JSON.parse(stored);
          setUser({ uid: parsed.uid, email: parsed.email, displayName: parsed.name });
          setProfile(parsed);
          setClaims({ admin: parsed.role === "admin" });
          setEmailVerified(true);
        } catch {
          localStorage.removeItem(DEMO_SESSION_KEY);
        }
      }
      setLoading(false);
      return undefined;
    }

    const unsubscribe = onAuthStateChanged(auth, async (firebaseUser) => {
      setUser(firebaseUser);
      if (firebaseUser) {
        try {
          await loadProfile(firebaseUser);
        } catch (error) {
          console.warn("[rentsaathi] Could not load profile", error);
          setProfile(null);
        }
      } else {
        setProfile(null);
        setClaims({});
        setEmailVerified(false);
      }
      setLoading(false);
    });
    return unsubscribe;
  }, [loadProfile]);

  const login = useCallback(
    async (email, password) => {
      if (demoMode) {
        const account = DEMO_CREDENTIALS.find(
          (item) => item.email === email.trim().toLowerCase() && item.password === password,
        );
        if (!account) {
          const error = new Error("Use one of the demo accounts listed on this page.");
          error.code = "auth/invalid-credential";
          throw error;
        }
        const demoProfile = demoProfileForEmail(account.email);
        const session = { ...demoProfile };
        setUser({ uid: session.uid, email: session.email, displayName: session.name });
        setProfile(session);
        setClaims({ admin: session.role === "admin" });
        setEmailVerified(true);
        localStorage.setItem(DEMO_SESSION_KEY, JSON.stringify(session));
        return session;
      }

      const credential = await signInWithEmailAndPassword(auth, email.trim().toLowerCase(), password);
      const nextProfile = await loadProfile(credential.user);
      return nextProfile || { uid: credential.user.uid, email: credential.user.email };
    },
    [loadProfile],
  );

  const signup = useCallback(
    async ({ name, email, password, role, phone, university }) => {
      if (!["student", "landlord"].includes(role)) {
        throw new Error("Choose whether you are a student or a landlord.");
      }
      if (demoMode) {
        const session = {
          uid: `demo-${role}-${Date.now()}`,
          name: name.trim(),
          email: email.trim().toLowerCase(),
          phone: phone || "",
          role,
          university: university || "",
          verificationStatus: role === "landlord" ? "pending" : "approved",
          documents: [],
          suspended: false,
          createdAt: new Date().toISOString(),
        };
        setUser({ uid: session.uid, email: session.email, displayName: session.name });
        setProfile(session);
        setClaims({ admin: false });
        setEmailVerified(true);
        localStorage.setItem(DEMO_SESSION_KEY, JSON.stringify(session));
        return session;
      }

      const credential = await createUserWithEmailAndPassword(auth, email.trim().toLowerCase(), password);
      await updateAuthProfile(credential.user, { displayName: name.trim() });
      const data = {
        name: name.trim(),
        email: email.trim().toLowerCase(),
        phone: phone || "",
        role,
        university: university || "",
        verificationStatus: role === "landlord" ? "pending" : "approved",
        documents: [],
        suspended: false,
        createdAt: serverTimestamp(),
      };
      await setDoc(doc(db, "users", credential.user.uid), data);
      // Unverified accounts can browse, but Firestore rules block listings, messages and reviews
      // until the owner clicks the link. In the emulator the link is shown in the Auth emulator UI.
      try {
        await sendEmailVerification(credential.user);
      } catch (error) {
        console.warn("[rentsaathi] Could not send the verification email", error);
      }
      const nextProfile = { uid: credential.user.uid, ...data };
      setProfile(nextProfile);
      setEmailVerified(false);
      return nextProfile;
    },
    [],
  );

  const resendVerification = useCallback(async () => {
    if (demoMode) return { demo: true };
    const currentUser = auth.currentUser;
    if (!currentUser) throw new Error("Sign in first.");
    const key = "rentsaathi.verificationLastSent";
    const last = Number(localStorage.getItem(key) || 0);
    const waitMs = 60_000;
    if (Date.now() - last < waitMs) {
      const seconds = Math.ceil((waitMs - (Date.now() - last)) / 1000);
      const error = new Error(`Please wait ${seconds} seconds before asking for another email.`);
      error.code = "auth/too-many-requests";
      throw error;
    }
    await sendEmailVerification(currentUser);
    localStorage.setItem(key, String(Date.now()));
    return { sent: true };
  }, []);

  const logout = useCallback(async () => {
    if (demoMode) {
      localStorage.removeItem(DEMO_SESSION_KEY);
      setUser(null);
      setProfile(null);
      setClaims({});
      setEmailVerified(false);
      return;
    }
    await signOut(auth);
  }, []);

  const resetPassword = useCallback(async (email) => {
    if (demoMode) return { demo: true };
    return sendPasswordResetEmail(auth, email.trim().toLowerCase());
  }, []);

  const updateUserProfile = useCallback(
    async (changes) => {
      if (!user) throw new Error("Sign in first.");
      if (demoMode) {
        const next = { ...profile, ...changes };
        setProfile(next);
        localStorage.setItem(DEMO_SESSION_KEY, JSON.stringify(next));
        return next;
      }
      await updateDoc(doc(db, "users", user.uid), changes);
      return loadProfile(user);
    },
    [loadProfile, profile, user],
  );

  const refreshProfile = useCallback(async () => {
    if (demoMode) return profile;
    return loadProfile(auth.currentUser);
  }, [loadProfile, profile]);

  const isAdmin = demoMode ? profile?.role === "admin" : claims?.admin === true;

  const value = useMemo(
    () => ({
      user,
      profile,
      loading,
      role: profile?.role || null,
      isAdmin,
      emailVerified: demoMode ? true : emailVerified,
      isAuthenticated: Boolean(user),
      signup,
      login,
      logout,
      resetPassword,
      resendVerification,
      updateUserProfile,
      refreshProfile,
    }),
    [
      user,
      profile,
      loading,
      isAdmin,
      emailVerified,
      signup,
      login,
      logout,
      resetPassword,
      resendVerification,
      updateUserProfile,
      refreshProfile,
    ],
  );

  return <AuthContext.Provider value={value}>{children}</AuthContext.Provider>;
}

export function useAuth() {
  return useContext(AuthContext);
}
