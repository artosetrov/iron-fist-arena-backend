/**
 * The account as its owner's client may see it. Never echo `password_hash`,
 * `device_id` (the guest-login secret), role or ban fields.
 */
export function publicUser(u: {
  id: string
  email: string | null
  username: string | null
  gold: number
  gems: number
}) {
  return { id: u.id, email: u.email, username: u.username, gold: u.gold, gems: u.gems }
}
