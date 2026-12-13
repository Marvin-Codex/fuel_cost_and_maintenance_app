# Security Baseline: Phase 2 - Data Privacy & Input Validation

**Date:** 2026-12-13
**Status:** Partially implemented

## ✅ Completed Security Hardening

### 1. HTTPS-First Network Protocol
**File:** [lib/services/api_service.dart](lib/services/api_service.dart)
- **Change:** Default base URL is `https://api.example.com` (was `http://localhost:8000`)
- **Validation:** Added `_validateBaseUrl()` static method that throws `ArgumentError` for HTTP URLs unless `allowInsecure=true` flag is explicitly set
- **Escape Hatch:** Constructor parameter `bool allowInsecure = false` for development/testing scenarios

**Impact:** Prevents man-in-the-middle attacks during API communication; credentials and PII protected by TLS encryption

### 2. Platform Cleartext Traffic Blocking
- **Android:** [android/app/src/main/AndroidManifest.xml](android/app/src/main/AndroidManifest.xml)
  ```xml
  <application android:usesCleartextTraffic="false">
  ```
  - Rejects all HTTP requests; only HTTPS connections allowed

- **iOS:** [ios/Runner/Info.plist](ios/Runner/Info.plist)
  ```xml
  <dict>
    <key>NSAppTransportSecurity</key>
    <dict>
      <key>NSAllowsArbitraryLoads</key>
      <false/>
      <key>NSExceptionDomains</key>
      <dict/>
    </dict>
  </dict>
  ```
  - Enforces ATS (App Transport Security); no arbitrary HTTP connections

**Impact:** Entirely blocks cleartext transport on both platforms; no downgrade attacks possible

### 3. UI Input Validation & Sanitization

#### a) Fuel Entry Dialog ([lib/main.dart:_showAddFuelDialog](lib/main.dart))
**Validation Rules:**
- `litres`: Not empty, max 1000L (in-line)
- `cost`: Not empty, max €10,000 (in-line)
- `odometer`: Not empty, max 9,999,999 km (in-line)

**Sanitization:**
- Trims whitespace
- Removes control characters (`[\x00-\x1F\x7F]`)
- Real-time error clearing on text change

#### b) Vehicle Editor Dialog ([lib/main.dart:_VehicleEditorDialog](lib/main.dart))
**Validation Rules:**
- Name: Not empty, max 100 chars
- Year: Valid between 1900 and current year + 1
- Tank/Lights: > 0, tank max 500L (safety check), consumption max 100 L/100km
- Seats: 1-20 range
- Payload: ≥ 0, max 50,000 kg

**Sanitization:**
- All text fields: Character filtering, max length enforcement via `TextField.maxLength`
- Removal of control characters
- `TextField.maxLength` props on all text inputs (compile-time safety)

#### c) Maintenance Log Dialog ([lib/screens/maintenance_page.dart:_add](lib/screens/maintenance_page.dart))
**Validation Rules:**
- Service type: Not empty, max 100 chars
- Odometer: Valid integer ≥ 0, max 9,999,999 km
- Cost: Valid amount ≥ 0, max €100,000
- Notes: Optional, max 500 chars

**Sanitization:**
- `replaceAll(RegExp(r'[\x00-\x1F\x7F]'), '')` for text fields
- Runtime length checks if `maxLength` not enforced (notes field)

## 🔒 Database Encryption Evaluation

**Current State:** Drift Native Mode (unencrypted SQLite)
**Trade-offs:** Fast, simple setup, but vulnerable to:
- Physical device theft
- Screen recording attacks
- Database extraction (SQLite browser tools)
- Malware capable of reading local storage

### Recommended: SQLCipher Integration

**Applies to:** [lib/database/app_database.dart](lib/database/app_database.dart)

#### Implementation Approach

**1. Add Dependency:**
```yaml
dependencies:
  sqlcipher_flutter: ^4.0.0  # or sqlcipher_flutter_libs
```

**2. Database Setup:**
```dart
import 'package:sqlcipher_flutter/sqlcipher_flutter_libs.dart';

// Instead of:
// return LazyDatabase(() => NativeDatabase.create(memoryDatabase));

// Use:
final secrets = await flutterSecureStorage.read(key: 'db_password');
final password = secrets ?? throw Exception('Database password not set');

return LazyDatabase(() async {
  final db = await NativeDatabase.create(
    memoryDatabase: false,
    path: dbPath,
    // Importantly: use NativeMode with worker configured with encryption
    open: (native) => native,
  );

  // Note: In practice, use EncryptedDatabase.create() from sqlcipher_flutter
  return db;
});
```

**3. Derive Encryption Key:**
```dart
import 'dart:crypto';

Future<String> derivePassword(String masterKey, String salt) async {
  final hmac = Hmac(sha256, utf8.encode(masterKey));
  final digest = hmac.convert(utf8.encode(salt));
  return bin16.encode(digest.bytes);
}
```

**4. Secure Storage for Master Key:**
```dart
final masterKey = await flutterSecureStorage.read(key: 'secure_master');

final encryptedDb = await EncryptedDatabase.create(
  worker: NativeMode(
    open: nativeOpen,
  ),
  open: open,
  password: masterKeyDerivedFromMasterKey,
);
```

#### Trade-offs Analysis

**Pros:**
- Encrypts entire database (vehicles, trips, fuel, GPS telemetry, maintenance)
- Protects against offline attacks; even stolen device protected
- Industry standard (used by WhatsApp, Signal, 1Password)

**Cons:**
- Performance penalty (~10-30% slower reads/writes on some platforms)
- Requires secure key storage mechanism (already have via flutter_secure_storage)
- Users may lose access if master key forgotten (no recovery, by design)
- Backup/restore complexity: exported SQLite files encrypted
- Database file size: ~30-40% larger due to encryption overhead

#### Recommendation

**Status:** Not implemented (future phase)

**Reasoning:** While valuable for mobile device security, the app targets offline-first car management where:
1. Device loss is the primary threat, not network traffic interception (already mitigated by HTTPS)
2. Users primarily share trip/maintenance history via cloud API, not by exporting SQLite
3. Performance impact impacts all components (planner, history browsing, maps)

**When to implement after**: If user requests data privacy explicitly or if app undergoes security audit with encryption requirement

### 4. Secure Storage Audit

**Current Implementation:** ✓ Contributes to database encryption concerns (see above)
- Uses [flutter_secure_storage: ^9.2.0](pubspec.yaml) for token storage
- Token refresh implemented with rotation in [ApiService](lib/services/api_service.dart)
- Should audit for potential key leakage before/after implementing database encryption

## 📋 Pending Security Tasks

1. **Database Encryption** (SQLCipher integration) - Architectural decision pending
2. **Certificate Pinning** - Evaluate for production if using self-signed HTTPS certificates
3. **Secure Key Derivation** - If database encryption implemented, should derive using PBKDF2/Argon2
4. **Security-Related Tests** - Add unit tests for sanitization logic

## 🎯 Next Phase: UI/UX Polish

Ready to proceed with:
- Skeleton loaders for data loading states
- Empty states with helpful messaging
- Pull-to-refresh support
- Dark mode accessibility audit
- Smooth transitions between pages

## 📊 Security Checklist

| Control | Status | Notes |
|---------|--------|-------|
| HTTPS enforcement | ✅ Implemented | Default secure, explicit allowInsecure flag |
| Cleartext traffic blocked | ✅ Implemented | Android/iOS strict blocking |
| Input validation | ✅ Implemented | Fuel, vehicle, maintenance dialogs |
| Input sanitization | ✅ Implemented | Control char removal, length limits |
| Database encryption | ⚪ TODO | Architectural decision required |
| API token security | ✅ FlutterSecureStorage | Ready for DB key sync |
| Certificate pinning | ⚪ TODO | Optional for production |
| Data export security | ⚪ TODO | Check if CSV/PDF needs encryption |
