import 'dart:typed_data';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_zxing/flutter_zxing.dart';
import 'package:openreads/core/helpers/friend_invite.dart';
import 'package:openreads/generated/locale_keys.g.dart';
import 'package:openreads/logic/cubit/friends_cubit.dart';
import 'package:openreads/logic/ja/identity.dart';
import 'package:openreads/ui/friends_screen/friend_actions.dart';
import 'package:permission_handler/permission_handler.dart';

/// My QR code to show a friend, and reading theirs (#33)
class FriendQrScreen extends StatefulWidget {
  const FriendQrScreen({super.key});

  @override
  State<FriendQrScreen> createState() => _FriendQrScreenState();
}

class _FriendQrScreenState extends State<FriendQrScreen> {
  late final _name =
      TextEditingController(text: context.read<FriendsCubit>().state.myName);
  late final _identity = Identity.load()
    ..then((identity) {
      if (mounted) warnIfKeyChanged(context.read<FriendsCubit>(), identity);
    });

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Uint8List? _qr(String text) {
    final result = zx.encodeBarcode(
      contents: text,
      params: EncodeParams(
        format: Format.qrCode,
        width: 600,
        height: 600,
        margin: 24,
        eccLevel: EccLevel.medium,
      ),
    );
    final data = result.data;
    if (!result.isValid || data == null) return null;
    return pngFromBytes(data, result.width ?? 600, result.height ?? 600);
  }

  Future<void> _scan() async {
    final cubit = context.read<FriendsCubit>();
    final messenger = ScaffoldMessenger.of(context);
    final text = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _QrScannerScreen()),
    );
    if (text == null || !mounted) return;

    final invite = FriendInvite.parse(text);
    void tell(String message) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    }

    if (invite == null) return tell(LocaleKeys.friend_qr_invalid.tr());
    if (invite.cardId == cubit.state.myId) {
      return tell(LocaleKeys.friend_qr_own.tr());
    }

    final existing = cubit.state.friendWithCardId(invite.cardId);
    if (existing?.pubkey == invite.publicKey) {
      return tell(LocaleKeys.friend_qr_known.tr(args: [existing!.name]));
    }
    // a key is of one friend only
    final withKey = cubit.state.friendWithKey(invite.publicKey);
    if (withKey != null) {
      return tell(LocaleKeys.friend_qr_key_used.tr(args: [withKey.name]));
    }
    if (existing != null) {
      // the id is on every card of the friend, anyone can copy it: the
      // names are shown, it's linked only if it's from their phone
      final link = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: Text(existing.pubkey == null
              ? LocaleKeys.friend_qr_link.tr(args: [existing.name, invite.name])
              : LocaleKeys.friend_key_changed
                  .tr(args: [existing.name, invite.name])),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(LocaleKeys.cancel.tr()),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(LocaleKeys.friend_key_replace.tr()),
            ),
          ],
        ),
      );
      if (link != true) return;
    }

    cubit.addFriendKey(
      cardId: invite.cardId,
      publicKey: invite.publicKey,
      name: invite.name,
    );
    tell(LocaleKeys.friend_added.tr(args: [existing?.name ?? invite.name]));
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<FriendsCubit>();

    return Scaffold(
      appBar: AppBar(title: Text(LocaleKeys.add_friend_qr.tr())),
      body: FutureBuilder<Identity>(
        future: _identity,
        builder: (context, snapshot) {
          final identity = snapshot.data;
          if (snapshot.hasError) {
            return Center(child: Text(LocaleKeys.internal_error.tr()));
          }
          if (identity == null) {
            return const Center(child: CircularProgressIndicator());
          }

          final name = _name.text.trim();
          final qr = name.isEmpty
              ? null
              : _qr(FriendInvite(
                  cardId: cubit.state.myId,
                  publicKey: identity.publicKey,
                  name: name,
                ).encode());

          return ListView(
            padding: const EdgeInsets.all(24),
            children: [
              TextField(
                controller: _name,
                maxLength: 50,
                decoration: InputDecoration(
                  labelText: LocaleKeys.my_display_name.tr(),
                ),
                onChanged: (value) {
                  cubit.setMyName(value);
                  setState(() {});
                },
              ),
              const SizedBox(height: 8),
              if (qr != null)
                Center(
                  child: Container(
                    // dark themes would make the code hard to read
                    color: Colors.white,
                    child: Image.memory(qr, width: 260, height: 260),
                  ),
                ),
              const SizedBox(height: 16),
              Text(
                LocaleKeys.add_friend_qr_hint.tr(),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton.icon(
                onPressed: _scan,
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(LocaleKeys.scan_friend_qr.tr()),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _QrScannerScreen extends StatefulWidget {
  const _QrScannerScreen();

  @override
  State<_QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<_QrScannerScreen> {
  bool _scanned = false;

  void _onScan(Code code) {
    final text = code.text;
    // the reader keeps scanning until the screen is closed
    if (_scanned || !mounted || !code.isValid || text == null) return;
    _scanned = true;
    Navigator.of(context).pop(text);
  }

  // the reader only logs camera errors (denied permission, no camera)
  void _onControllerCreated(CameraController? controller, Exception? error) {
    if (error == null || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(LocaleKeys.camera_error.tr()),
        action: SnackBarAction(
          label: LocaleKeys.open_settings.tr(),
          onPressed: openAppSettings,
        ),
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(title: Text(LocaleKeys.scan_friend_qr.tr())),
      body: ReaderWidget(
        onScan: _onScan,
        onControllerCreated: _onControllerCreated,
        codeFormat: Format.qrCode,
        showGallery: false,
        showToggleCamera: false,
        cropPercent: 0.8,
        scanDelaySuccess: Duration.zero,
      ),
    );
  }
}
