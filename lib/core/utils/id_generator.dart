import 'package:uuid/uuid.dart';

/// Abstraction for generating entity identifiers (UUID v4).
///
/// Keeping ID generation behind an interface lets domain services and tests
/// supply deterministic IDs without touching global state.
abstract interface class IdGenerator {
  String nextId();
}

class UuidV4Generator implements IdGenerator {
  const UuidV4Generator([this._uuid = const Uuid()]);

  final Uuid _uuid;

  @override
  String nextId() => _uuid.v4();
}
