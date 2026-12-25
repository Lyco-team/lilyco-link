import 'dart:async';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/ui/icons/icons.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/prism_ui.dart';

import 'lilyco_config.dart';
import 'lilyco_state.dart';

class LilycoAuthView extends ConsumerStatefulWidget {
  const LilycoAuthView({super.key});

  @override
  ConsumerState<LilycoAuthView> createState() => _LilycoAuthViewState();
}

class _LilycoAuthViewState extends ConsumerState<LilycoAuthView> {
  final _accountController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLogin = true;
  bool _obscurePassword = true;
  String? _localError;

  @override
  void dispose() {
    _accountController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final copy = LilycoCopy.of(context);
    final account = _accountController.text.trim();
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (account.isEmpty) {
      setState(() {
        _localError = _isLogin
            ? copy.emptyAccountError
            : copy.emptyUsernameError;
      });
      return;
    }
    if (password.length < 8) {
      setState(() => _localError = copy.weakPasswordError);
      return;
    }
    setState(() => _localError = null);
    final controller = ref.read(lilycoControllerProvider.notifier);
    if (_isLogin) {
      await controller.login(account: account, password: password);
    } else {
      await controller.register(
        username: account,
        email: email,
        password: password,
      );
    }
  }

  Widget _buildHeader(BuildContext context, LilycoCopy copy) {
    final colors = context.colorScheme;
    return Column(
      spacing: 10,
      children: [
        DecoratedBox(
          decoration: ShapeDecoration(
            color: colors.primaryContainer,
            shape: AppShape.xl,
          ),
          child: SizedBox.square(
            dimension: 64,
            child: Center(
              child: GlyphIcon(
                AppGlyphs.bolt,
                size: 30,
                fill: 1,
                color: colors.onPrimaryContainer,
              ),
            ),
          ),
        ),
        Text(
          copy.brandTitle,
          style: AppTextStyle.title1.of(context, emphasized: true),
        ),
        Text(
          copy.authSubtitle,
          textAlign: TextAlign.center,
          style: AppTextStyle.footnote
              .of(context)
              .copyWith(color: colors.onSurfaceVariant),
        ),
      ],
    );
  }

  Widget _buildFormFields(BuildContext context, LilycoCopy copy) {
    final colors = context.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        TextFormField(
          controller: _accountController,
          autocorrect: false,
          textInputAction: TextInputAction.next,
          decoration: InputDecoration(
            hintText: _isLogin ? copy.accountLabel : copy.usernameLabel,
            prefixIcon: GlyphIcon(
              AppGlyphs.account,
              size: 20,
              color: colors.onSurfaceVariant,
            ),
          ),
        ),
        if (!_isLogin)
          TextFormField(
            controller: _emailController,
            autocorrect: false,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              hintText: copy.emailLabel,
              prefixIcon: GlyphIcon(
                AppGlyphs.send,
                size: 20,
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
        TextFormField(
          controller: _passwordController,
          obscureText: _obscurePassword,
          autocorrect: false,
          textInputAction: TextInputAction.done,
          onFieldSubmitted: (_) => unawaited(_submit()),
          decoration: InputDecoration(
            hintText: copy.passwordLabel,
            prefixIcon: GlyphIcon(
              AppGlyphs.lock,
              size: 20,
              color: colors.onSurfaceVariant,
            ),
            suffixIcon: IconButton(
              tooltip: _obscurePassword ? copy.showPassword : copy.hidePassword,
              onPressed: () {
                setState(() => _obscurePassword = !_obscurePassword);
              },
              icon: GlyphIcon(
                _obscurePassword ? AppGlyphs.eye : AppGlyphs.eyeOff,
                size: 20,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildErrorBanner(BuildContext context, String message) {
    final colors = context.colorScheme;
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.errorContainer,
        shape: AppShape.md,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          spacing: 8,
          children: [
            GlyphIcon(
              AppGlyphs.warning,
              size: 18,
              color: colors.onErrorContainer,
            ),
            Expanded(
              child: Text(
                message,
                style: AppTextStyle.footnote
                    .of(context)
                    .copyWith(color: colors.onErrorContainer),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final copy = LilycoCopy.of(context);
    final colors = context.colorScheme;
    final state = ref.watch(lilycoControllerProvider);
    final error = _localError ?? state.error;
    final loading = state.busy || state.syncing;

    return Surface(
      color: SurfaceLevel.page.colorOf(colors),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 20,
                children: [
                  _buildHeader(context, copy),
                  DecoratedBox(
                    decoration: ShapeDecoration(
                      color: colors.surfaceContainerLow,
                      shape: AppShape.xl.copyWith(
                        side: BorderSide(color: colors.outlineVariant),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 16,
                        children: [
                          SegmentedControl<bool>(
                            segments: [
                              (true, copy.loginTab),
                              (false, copy.registerTab),
                            ],
                            value: _isLogin,
                            onChanged: (value) {
                              setState(() {
                                _isLogin = value;
                                _localError = null;
                              });
                              ref
                                  .read(lilycoControllerProvider.notifier)
                                  .clearMessages();
                            },
                          ),
                          _buildFormFields(context, copy),
                          if (error != null && error.isNotEmpty)
                            _buildErrorBanner(context, error),
                          FilledButton(
                            onPressed: loading ? null : _submit,
                            child: loading
                                ? const SizedBox.square(
                                    dimension: 20,
                                    child: ActivityIndicator(),
                                  )
                                : Text(
                                    _isLogin
                                        ? copy.loginAction
                                        : copy.registerAction,
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      TextButton(
                        onPressed: () {
                          unawaited(
                            ref
                                .read(lilycoControllerProvider.notifier)
                                .setSimpleMode(false),
                          );
                        },
                        child: Text(copy.skipToProMode),
                      ),
                      TextButton(
                        onPressed: () {
                          unawaited(dialogs.openUrl(LilycoConfig.portalUrl));
                        },
                        child: Text(copy.officialPortal),
                      ),
                    ],
                  ),
                  Text(
                    copy.complianceNotice,
                    textAlign: TextAlign.center,
                    style: AppTextStyle.caption1
                        .of(context)
                        .copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
