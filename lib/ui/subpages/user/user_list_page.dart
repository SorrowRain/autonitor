import 'dart:convert';
import 'package:autonitor/models/twitter_user.dart';
import 'package:autonitor/ui/components/user_list_tile.dart';
import 'package:autonitor/ui/components/profile_change_card.dart';
import 'package:autonitor/repositories/analysis_report_repository.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:autonitor/ui/subpages/user/profile/user_detail_page.dart';
import '../../../l10n/app_localizations.dart';
import '../../../providers/report_providers.dart';
import 'package:autonitor/providers/media_provider.dart';

class UserListPage extends ConsumerStatefulWidget {
  final String ownerId;
  final String categoryKey;
  final String title;
  final List<TwitterUser>? overrideUsers;
  final String? subtitle;

  const UserListPage({
    super.key,
    required this.ownerId,
    required this.categoryKey,
    required this.title,
    this.overrideUsers,
    this.subtitle,
  });

  @override
  ConsumerState<UserListPage> createState() => _UserListPageState();
}

class _UserListPageState extends ConsumerState<UserListPage> {
  // [恢复] 路由动画检测，确保转场动画完成后再加载数据
  bool _routeAnimationCompleted = false;
  late final ScrollController _scrollController;
  int _overridePage = 1;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final route = ModalRoute.of(context);
      final animation = route?.animation;

      if (animation == null) {
        _markRouteCompleted();
        return;
      }

      if (animation.status == AnimationStatus.completed) {
        _markRouteCompleted();
      } else {
        late final AnimationStatusListener listener;
        listener = (status) {
          if (status == AnimationStatus.completed) {
            animation.removeStatusListener(listener);
            _markRouteCompleted();
          }
        };
        animation.addStatusListener(listener);
      }
    });
  }

  void _markRouteCompleted() {
    if (!mounted) return;
    setState(() {
      _routeAnimationCompleted = true;
    });
  }

  // 字符串清洗函数：修复 UTF-16 错误
  String _sanitizeJson(String input) {
    try {
      // 尝试通过 round-trip 替换掉不合法的 surrogate pair
      return utf8.decode(utf8.encode(input), allowMalformed: true);
    } catch (_) {
      // 极端情况返回空 JSON 对象防止崩溃
      return '{}';
    }
  }

  Widget _buildSuspendedBanner(BuildContext context) {
    if (widget.categoryKey == 'suspended') {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 800),
          child: AspectRatio(
            aspectRatio: 1500 / 500,
            child: Image.asset(
              'assets/suspended_banner.png',
              fit: BoxFit.cover,
            ),
          ),
        ),
      );
    }
    return const SizedBox.shrink();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    // 1. 定义 Provider 参数
    final param = UserListParam(
      ownerId: widget.ownerId,
      categoryKey: widget.categoryKey,
    );

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title),
            if (widget.subtitle != null && widget.subtitle!.isNotEmpty)
              Text(
                widget.subtitle!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
      body: !_routeAnimationCompleted
          ? const Center(child: CircularProgressIndicator())
          : Builder(
              builder: (context) {
                // 2. 只有动画完成后，才开始 watch 数据
                final AsyncValue<UserPagedListState> pagedListAsync;
                if (widget.overrideUsers != null) {
                  const pageSize = 20;
                  final allUsers = widget.overrideUsers!;
                  final start = (_overridePage - 1) * pageSize;
                  final pageUsers = start >= allUsers.length
                      ? <TwitterUser>[]
                      : allUsers.skip(start).take(pageSize).toList();
                  pagedListAsync = AsyncData(
                    UserPagedListState(
                      users: pageUsers,
                      totalCount: allUsers.length,
                      currentPage: _overridePage,
                      pageSize: pageSize,
                    ),
                  );
                } else {
                  pagedListAsync = ref.watch(userListProvider(param));
                }
                final mediaDirAsync = ref.watch(appSupportDirProvider);

                return mediaDirAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (err, stack) =>
                      Center(child: Text('Media Error: $err')),
                  data: (mediaDir) {
                    return pagedListAsync.when(
                      loading: () =>
                          const Center(child: CircularProgressIndicator()),
                      error: (err, stack) => Center(
                        child: Padding(
                          padding: const EdgeInsets.all(16.0),
                          child: Text(
                            '${l10n.failed_to_load_user_list}: $err',
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                      data: (pagedState) {
                        if (pagedState.users.isEmpty) {
                          return Center(
                            child: Text(l10n.no_users_in_this_category),
                          );
                        }

                        void goToPage(int page) {
                          if (page < 1 || page > pagedState.totalPages) {
                            return;
                          }
                          if (widget.overrideUsers != null) {
                            setState(() => _overridePage = page);
                          } else {
                            ref
                                .read(userListProvider(param).notifier)
                                .setPage(page);
                          }
                          _scrollController.jumpTo(0);
                        }

                        // [新增] 检查是否需要显示 Banner
                        final bool showBanner =
                            widget.categoryKey == 'suspended';

                        return Focus(
                          autofocus: true,
                          onKeyEvent: (node, event) {
                            if (event is! KeyDownEvent) {
                              return KeyEventResult.ignored;
                            }
                            if (event.logicalKey ==
                                LogicalKeyboardKey.arrowLeft) {
                              if (pagedState.currentPage > 1) {
                                goToPage(pagedState.currentPage - 1);
                                return KeyEventResult.handled;
                              }
                            } else if (event.logicalKey ==
                                LogicalKeyboardKey.arrowRight) {
                              if (pagedState.currentPage <
                                  pagedState.totalPages) {
                                goToPage(pagedState.currentPage + 1);
                                return KeyEventResult.handled;
                              }
                            }
                            return KeyEventResult.ignored;
                          },
                          child: Column(
                            children: [
                              Expanded(
                                child: ListView.builder(
                                  controller: _scrollController,
                                  // [修改] 如果有 Banner，列表总数 + 1
                                  itemCount:
                                      pagedState.users.length +
                                      (showBanner ? 1 : 0),
                                  itemBuilder: (context, index) {
                                    // [新增] 处理 Banner 的显示逻辑
                                    if (showBanner) {
                                      if (index == 0) {
                                        return _buildSuspendedBanner(context);
                                      }
                                      // 如果是 Banner 模式，用户数据的索引需要减 1
                                      final user = pagedState.users[index - 1];
                                      return Center(
                                        child: ConstrainedBox(
                                          constraints: const BoxConstraints(
                                            maxWidth: 800,
                                          ),
                                          child: _buildListItem(
                                            context,
                                            user,
                                            mediaDir,
                                          ),
                                        ),
                                      );
                                    }

                                    // [原有逻辑] 正常渲染
                                    return Center(
                                      child: ConstrainedBox(
                                        constraints: const BoxConstraints(
                                          maxWidth: 800,
                                        ),
                                        child: _buildListItem(
                                          context,
                                          pagedState.users[index],
                                          mediaDir,
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                              _PaginationControls(
                                currentPage: pagedState.currentPage,
                                totalPages: pagedState.totalPages,
                                totalCount: pagedState.totalCount,
                                onPageChanged: (page) => goToPage(page),
                              ),
                            ],
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
    );
  }

  Widget _buildListItem(
    BuildContext context,
    TwitterUser user,
    String? mediaDir,
  ) {
    // Comparison rows have a profile but no field-level diff. Render those
    // as ordinary people, not as empty profile-change cards.
    if (widget.categoryKey == 'profile_update' && user is ProfileSnapshotUser) {
      try {
        final jsonContent = _sanitizeJson(user.jsonSnapshot);

        final data = jsonDecode(jsonContent);

        DateTime timestamp = DateTime.fromMillisecondsSinceEpoch(0);
        if (data['timestamp'] != null) {
          timestamp = DateTime.parse(data['timestamp']);
        }

        final String heroTag =
            'profile_diff_${user.restId}_${timestamp.millisecondsSinceEpoch}';

        void onTapAction() {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => UserDetailPage(
                key: ValueKey(user.restId),
                user: user,
                ownerId: widget.ownerId,
                heroTag: heroTag,
              ),
            ),
          );
        }

        return ProfileChangeCard(
          jsonContent: jsonContent,
          timestamp: timestamp,
          onTap: onTapAction,
          mediaDir: mediaDir,
          heroTag: heroTag,
          avatarLocalPath: user.avatarLocalPath,
        );
      } catch (e) {
        return const SizedBox.shrink();
      }
    }

    void onTapAction() {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => UserDetailPage(
            key: ValueKey(user.restId),
            user: user,
            ownerId: widget.ownerId,
          ),
        ),
      );
    }

    return UserListTile(
      key: ValueKey(user.restId),
      user: user,
      mediaDir: mediaDir,
      onTap: onTapAction,
    );
  }
}

// ---------------------------------------------------------------------------
// 分页控制组件 (遵循 MD3 风格)
// ---------------------------------------------------------------------------
class _PaginationControls extends StatelessWidget {
  final int currentPage;
  final int totalPages;
  final int totalCount;
  final ValueChanged<int> onPageChanged;

  const _PaginationControls({
    required this.currentPage,
    required this.totalPages,
    required this.totalCount,
    required this.onPageChanged,
  });

  void _showJumpDialog(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final controller = TextEditingController();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) {
        final viewInsets = MediaQuery.of(context).viewInsets;

        void clampValue() {
          final text = controller.text;
          if (text.isEmpty) return;
          final value = int.tryParse(text);
          if (value == null) return;
          final clamped = value.clamp(1, totalPages);
          if (clamped.toString() != text) {
            controller.value = TextEditingValue(
              text: clamped.toString(),
              selection: TextSelection.collapsed(
                offset: clamped.toString().length,
              ),
            );
          }
        }

        controller.addListener(clampValue);

        return Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + viewInsets.bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: '${l10n.jump_to_page} (1-$totalPages)',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                autofocus: true,
                onSubmitted: (_) {
                  final page = int.tryParse(controller.text);
                  if (page != null) {
                    onPageChanged(page);
                    Navigator.pop(context);
                  }
                },
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  final page = int.tryParse(controller.text);
                  if (page != null) {
                    onPageChanged(page);
                    Navigator.pop(context);
                  }
                },
                child: Text(l10n.ok),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: colorScheme.surface,
        border: Border(top: BorderSide(color: colorScheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Previous Button
            IconButton.filledTonal(
              icon: const Icon(Icons.chevron_left),
              onPressed: currentPage > 1
                  ? () => onPageChanged(currentPage - 1)
                  : null,
            ),
            const SizedBox(width: 16),

            // Page Indicator (Clickable) - 使用 Flexible 防止溢出
            Flexible(
              child: InkWell(
                onTap: totalPages > 1 ? () => _showJumpDialog(context) : null,
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Tooltip(
                        message: l10n.jump_to_page,
                        child: Text(
                          '$currentPage / $totalPages',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            fontFeatures: [const FontFeature.tabularFigures()],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      Text(
                        l10n.total(totalCount),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(width: 16),

            // Next Button
            IconButton.filledTonal(
              icon: const Icon(Icons.chevron_right),
              onPressed: currentPage < totalPages
                  ? () => onPageChanged(currentPage + 1)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
