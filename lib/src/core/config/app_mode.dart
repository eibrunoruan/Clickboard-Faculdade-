import 'package:flutter/foundation.dart';

const bool _demoModeRequested =
    bool.fromEnvironment('DEMO_MODE', defaultValue: false);
const bool _firebaseRequested =
    bool.fromEnvironment('USE_FIREBASE', defaultValue: true);

bool get isDemoMode => kDebugMode && _demoModeRequested;

bool get firebaseEnabled => _firebaseRequested && !isDemoMode;
