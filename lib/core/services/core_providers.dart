import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../utils/clock.dart';
import '../utils/id_generator.dart';

final clockProvider = Provider<Clock>((ref) => const SystemClock());

final idGeneratorProvider = Provider<IdGenerator>(
  (ref) => const UuidV4Generator(),
);
