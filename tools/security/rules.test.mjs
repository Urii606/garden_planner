import { readFile } from 'node:fs/promises';
import { after, before, beforeEach, test } from 'node:test';
import { initializeTestEnvironment, assertFails, assertSucceeds } from '@firebase/rules-unit-testing';
import { doc, getDoc, getDocs, collection, setDoc, updateDoc, deleteDoc, Timestamp } from 'firebase/firestore';
import { ref, uploadBytes, getBytes, deleteObject } from 'firebase/storage';

let env;
before(async () => {
  env = await initializeTestEnvironment({
    projectId: 'demo-garden-planner',
    firestore: { host: '127.0.0.1', port: 8080, rules: await readFile(new URL('../../firestore.rules', import.meta.url), 'utf8') },
    storage: { host: '127.0.0.1', port: 9199, rules: await readFile(new URL('../../storage.rules', import.meta.url), 'utf8') },
  });
});
beforeEach(async () => { await env.clearFirestore(); await env.clearStorage(); });
after(async () => { await env?.cleanup(); });

const models = {
  plots: { name: 'Теплиця', description: '3×6' },
  plants: { name: 'Томат', species: '', quantity: 2, plotId: null, plantedAt: null, photoUrl: null, photoPath: null },
  tasks: { title: 'Полив', type: 'Полив', plantId: null, dueAt: Timestamp.now(), done: false },
};
for (const [kind, data] of Object.entries(models)) {
  test(`${kind}: owner CRUD; other users and anonymous denied`, async () => {
    const own = env.authenticatedContext('alice').firestore();
    const other = env.authenticatedContext('bob').firestore();
    const anonymous = env.unauthenticatedContext().firestore();
    const path = `users/alice/${kind}/record`;
    await assertSucceeds(setDoc(doc(own, path), data));
    await assertSucceeds(getDoc(doc(own, path)));
    await assertSucceeds(getDocs(collection(own, `users/alice/${kind}`)));
    await assertSucceeds(updateDoc(doc(own, path), data));
    for (const db of [other, anonymous]) {
      await assertFails(getDoc(doc(db, path)));
      await assertFails(getDocs(collection(db, `users/alice/${kind}`)));
      await assertFails(setDoc(doc(db, path), data));
      await assertFails(deleteDoc(doc(db, path)));
    }
    await assertSucceeds(deleteDoc(doc(own, path)));
  });
}
test('schema rejects invalid quantities, dates and password hashes', async () => {
  const db = env.authenticatedContext('alice').firestore();
  await assertFails(setDoc(doc(db, 'users/alice/plants/bad'), { ...models.plants, quantity: -1 }));
  await assertFails(setDoc(doc(db, 'users/alice/tasks/bad'), { ...models.tasks, dueAt: 'tomorrow' }));
  await assertFails(setDoc(doc(db, 'users/alice'), { revision: 1, PasswordHash: 'forbidden' }));
});
test('storage owner upload/read/delete; foreign users denied', async () => {
  const path = 'users/alice/plants/plant/photo.jpg';
  const own = ref(env.authenticatedContext('alice').storage(), path);
  const other = ref(env.authenticatedContext('bob').storage(), path);
  const anonymous = ref(env.unauthenticatedContext().storage(), path);
  await assertSucceeds(uploadBytes(own, new Uint8Array([255, 216, 255]), { contentType: 'image/jpeg' }));
  await assertSucceeds(getBytes(own));
  for (const target of [other, anonymous]) {
    await assertFails(getBytes(target));
    await assertFails(uploadBytes(target, new Uint8Array([1]), { contentType: 'image/jpeg' }));
    await assertFails(deleteObject(target));
  }
  await assertSucceeds(deleteObject(own));
});
test('storage rejects non-images and oversize uploads', async () => {
  const own = ref(env.authenticatedContext('alice').storage(), 'users/alice/plants/plant/bad');
  await assertFails(uploadBytes(own, new Uint8Array([1]), { contentType: 'text/plain' }));
  await assertFails(uploadBytes(own, new Uint8Array(5 * 1024 * 1024 + 1), { contentType: 'image/jpeg' }));
});
