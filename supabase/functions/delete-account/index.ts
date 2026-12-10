// Google Play requires in-app account deletion. Rows cascade from auth.users.
import { admin, json, serveUser } from "../_shared/http.ts";

serveUser(async (userId) => {
  const { error } = await admin().auth.admin.deleteUser(userId);
  if (error) throw error;
  return json({ ok: true });
});
