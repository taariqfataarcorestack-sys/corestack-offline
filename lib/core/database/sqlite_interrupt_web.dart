import 'package:flutter/foundation.dart' show visibleForTesting;

@visibleForTesting
void Function(int handleAddress)? debugOnInterruptSqliteHandle;

void interruptSqliteHandle(int address) {
  debugOnInterruptSqliteHandle?.call(address);
}
