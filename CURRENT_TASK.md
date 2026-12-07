# CURRENT_TASK — Tutorly

> املأ هذا الملف عند بدء مهمة جديدة، واحذف محتواه عند الإنهاء. لا تتركه قديمًا.

## المهمة الحالية

- **المرحلة 1 (مُنجزة — commit `8c98963`):** تنظيف الملفات والكود الميت وتحديث التوثيق و`.gitignore`.
- **المرحلة 2 (مُنجزة — commit `74cf3c7`):** بناء وتوثيق واختبار نظام النسخ الاحتياطي المحلي المشفّر (`PBKDF2-HMAC-SHA256 + AES-256-GCM`) والاستعادة الذرية الشاملة عبر `BackupCrypto` + `DatabaseHelper.exportAll/importAll` + `BackupRepository` + `LocalBackupService` + `BackupScreen`.
- **توقيع الإصدار (`SEC-04` — commit `04c2e69`):** إعداد مفاتيح Debug وRelease خارج المستودع وربط `key.properties` في `build.gradle.kts`.
- **المرحلة 3 (مُنجزة):** ربط Google Sign-In + Google Drive AppData (`appDataFolder`, Zero-Knowledge `.tutorlybak`) عبر `GoogleAuthService` + `GoogleDriveBackupService` + `CloudBackupProvider` + تحديث `BackupScreen` و`SettingsScreen` و`PrivacyPolicyScreen` + صفحة `docs/privacy-policy.html` + اختبارات `test/cloud_backup_drive_test.dart`.
