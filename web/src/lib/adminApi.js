import { httpsCallable } from "firebase/functions";

import { demoMode, functions } from "./firebase.js";
import { demoUsers } from "../data/demoListings.js";
import { demoId, getDemoCollection, setDemoCollection } from "./demoStore.js";

const DEMO_KEY = "demoAdmins";

function demoAdmins() {
  return getDemoCollection(
    DEMO_KEY,
    demoUsers
      .filter((user) => user.role === "admin")
      .map((user) => ({ uid: user.uid, email: user.email, displayName: user.name, demo: true })),
  );
}

function call(action, payload = {}) {
  const callable = httpsCallable(functions, "manageAdmins");
  return callable({ action, ...payload }).then((response) => response.data);
}

export async function listAdmins() {
  if (demoMode) return { admins: demoAdmins() };
  return call("list");
}

export async function createAdmin({ email, name, password }) {
  if (demoMode) {
    const admins = demoAdmins();
    if (admins.some((admin) => admin.email === email.toLowerCase())) {
      throw new Error("An account with this email already exists.");
    }
    const admin = { uid: demoId("admin"), email: email.toLowerCase(), displayName: name, demo: true };
    setDemoCollection(DEMO_KEY, [...admins, admin]);
    return admin;
  }
  return call("create", { email, name, password });
}

export async function revokeAdmin(uid) {
  if (demoMode) {
    const admins = demoAdmins();
    if (admins.length <= 1) throw new Error("The last administrator cannot be removed.");
    setDemoCollection(DEMO_KEY, admins.filter((admin) => admin.uid !== uid));
    return { uid, revoked: true };
  }
  return call("revoke", { uid });
}
