/// Built-in Ed25519 public keys, base64url of the raw 32-byte key.
///
/// Leave this empty. Conductor phones cache keys from `ticket_signing_keys`
/// while they still have a signal. Add a previous key here only when rotating,
/// so a phone that has not been online since the rotation can still verify
/// tickets it already knows how to read. The private key stays in the
/// TICKET_SIGNING_PRIVATE_KEY function secret and must not be committed.
const Map<String, String> builtInTicketPublicKeys = {};
