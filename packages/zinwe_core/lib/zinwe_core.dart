/// Zinwe app core shared by both apps: environment and flavours, secure
/// token storage, session state, the signed-in / signed-out router, the live
/// channel, the encrypted offline store with its sync engine and outbox,
/// and push (FCM, channels, links, the approval actions).
library;

export 'src/device/device_identity.dart';
export 'src/env/app_environment.dart';
export 'src/env/app_kind.dart';
export 'src/env/flavor.dart';
export 'src/env/store_link.dart';
export 'src/files/drive_uploads.dart';
export 'src/files/file_providers.dart';
export 'src/live/ids.dart';
export 'src/live/io_live_deps.dart';
export 'src/live/live_client.dart';
export 'src/live/live_runtime.dart';
export 'src/live/machine.dart';
export 'src/live/order.dart';
export 'src/live/types.dart';
export 'src/providers.dart';
export 'src/push/firebase_push_messaging.dart';
export 'src/push/notify_bridge.dart';
export 'src/push/push_background.dart'
    show
        ApprovalDecider,
        ApprovalResult,
        hiddenNotificationFor,
        notificationFor,
        publicTitleFor,
        showDataOnly,
        zinweFirebaseBackground,
        zinweNotifyDispatcher;
export 'src/push/push_channels.dart';
export 'src/push/push_data.dart';
export 'src/push/push_guard.dart';
export 'src/push/push_link.dart';
export 'src/push/push_messaging.dart';
export 'src/push/push_runtime.dart';
export 'src/router/zinwe_router.dart';
export 'src/session/consent_gate.dart';
export 'src/session/member_sign_in.dart';
export 'src/session/session_controller.dart';
export 'src/session/session_state.dart';
export 'src/session/version_gate.dart';
export 'src/storage/key_value_store.dart';
export 'src/storage/token_store.dart';
export 'src/store/chat_source.dart';
export 'src/store/local_store.dart';
export 'src/store/outbox.dart';
export 'src/store/schema.dart' hide Outbox;
export 'src/store/store_keeper.dart';
export 'src/store/store_runtime.dart';
export 'src/store/sync_engine.dart';
