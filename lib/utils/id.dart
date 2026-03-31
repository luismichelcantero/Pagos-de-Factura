import 'package:uuid/uuid.dart';

class IdGen {
  static const _uuid = Uuid();
  static String newId() => _uuid.v4();
}
