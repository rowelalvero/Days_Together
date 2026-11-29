/// The `users.display_name` that `handle_new_user()` (see
/// supabase/migrations/20260712000002_fix_rls_recursion.sql) gives every new
/// account. A stand-in, not a name the user chose: it must never count as
/// "has a name" (onboarding) or be pre-filled as one (the avatar step).
const String placeholderDisplayName = 'New User';
