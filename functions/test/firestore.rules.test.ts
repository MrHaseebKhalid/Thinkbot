/**
 * Security-rules tests for firestore.rules.
 *
 * They need the Firestore emulator, so they only run under
 * `npm run test:rules` (which starts it). A plain `npm test` skips them.
 */
import { readFileSync } from "node:fs";
import { resolve } from "node:path";

import {
  RulesTestEnvironment,
  assertFails,
  assertSucceeds,
  initializeTestEnvironment,
} from "@firebase/rules-unit-testing";
import { deleteDoc, doc, getDoc, setDoc, updateDoc } from "firebase/firestore";
import { afterAll, beforeAll, beforeEach, describe, it } from "vitest";

const emulator = process.env.FIRESTORE_EMULATOR_HOST;

describe.skipIf(!emulator)("firestore.rules", () => {
  let env: RulesTestEnvironment;
  const chatPath = "users/alice/conversations/c1";
  const chat = { title: "Trip plan", createdAt: 1, updatedAt: 2 };
  const message = { role: "user", content: "Hi", createdAt: 3 };

  beforeAll(async () => {
    env = await initializeTestEnvironment({
      projectId: "demo-thinkbot",
      firestore: { rules: readFileSync(resolve(process.cwd(), "../firestore.rules"), "utf8") },
    });
  });

  beforeEach(() => env.clearFirestore());
  afterAll(() => env.cleanup());

  const as = (uid: string) => env.authenticatedContext(uid).firestore();

  it("lets an owner create, read and rename their chat", async () => {
    const db = as("alice");
    await assertSucceeds(setDoc(doc(db, chatPath), chat));
    await assertSucceeds(getDoc(doc(db, chatPath)));
    await assertSucceeds(updateDoc(doc(db, chatPath), { title: "Renamed" }));
    await assertSucceeds(deleteDoc(doc(db, chatPath)));
  });

  it("hides one user's chats from everyone else", async () => {
    await assertSucceeds(setDoc(doc(as("alice"), chatPath), chat));
    await assertFails(getDoc(doc(as("bob"), chatPath)));
    await assertFails(setDoc(doc(as("bob"), chatPath), chat));
    await assertFails(getDoc(doc(env.unauthenticatedContext().firestore(), chatPath)));
  });

  it("rejects malformed chat and message documents", async () => {
    const db = as("alice");
    await assertFails(setDoc(doc(db, chatPath), { ...chat, title: "" }));
    await assertFails(setDoc(doc(db, chatPath), { ...chat, admin: true }));
    await assertFails(setDoc(doc(db, `${chatPath}/messages/m1`), { ...message, role: "system" }));
  });

  it("keeps messages append-only", async () => {
    const db = as("alice");
    const ref = doc(db, `${chatPath}/messages/m1`);
    await assertSucceeds(setDoc(ref, message));
    await assertFails(updateDoc(ref, { content: "edited" }));
    await assertSucceeds(deleteDoc(ref));
  });

  it("never exposes usage counters to clients", async () => {
    const db = as("alice");
    await assertFails(getDoc(doc(db, "usage/alice/days/2026-12-23")));
    await assertFails(setDoc(doc(db, "usage/alice/days/2026-12-23"), { count: 0 }));
  });
});
