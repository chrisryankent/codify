import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../firebase_options.dart';
import 'notification_service.dart';
import 'storage_service.dart';

const String _learningReminderUniqueName = 'codify.periodic.learning.reminder';
const String _learningReminderTaskName = 'codify.learningReminder';

@pragma('vm:entry-point')
void codifyBackgroundCallbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();

    try {
      if (Firebase.apps.isEmpty) {
        try {
          await Firebase.initializeApp(
            options: DefaultFirebaseOptions.currentPlatform,
          );
        } catch (e) {
          debugPrint('Background Firebase initialization failed: $e');
        }
      }

      final storage = StorageService();
      await storage.init();

      if (!storage.areLessonRemindersEnabled() || storage.getUser() == null) {
        return true;
      }

      await NotificationService().initialize();
      await NotificationService().showPracticeReminder();
      return true;
    } catch (e) {
      debugPrint('Background task failed: $taskName $e');
      return true;
    }
  });
}

Future<void> initializeBackgroundTasks() async {
  if (kIsWeb || (!Platform.isAndroid && !Platform.isIOS)) return;

  try {
    await Workmanager().initialize(codifyBackgroundCallbackDispatcher);
    await Workmanager().registerPeriodicTask(
      _learningReminderUniqueName,
      _learningReminderTaskName,
      frequency: const Duration(hours: 6),
      initialDelay: const Duration(hours: 2),
      existingWorkPolicy: ExistingPeriodicWorkPolicy.update,
      constraints: Constraints(networkType: NetworkType.notRequired),
    );
  } catch (e) {
    debugPrint('Background tasks unavailable: $e');
  }
}
