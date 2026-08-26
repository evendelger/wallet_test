import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import 'package:wallet_test/core/theme/app_tokens.dart';
import 'package:wallet_test/features/address/address_display.dart';
import 'package:wallet_test/features/address/address_tile_bloc.dart';

class AddressTile extends StatefulWidget {
  const AddressTile({
    super.key,
    required this.address,
    required this.network,
  });

  final String address;
  final String network;

  @override
  State<AddressTile> createState() => _AddressTileState();
}

class _AddressTileState extends State<AddressTile> {
  late final AddressTileBloc _bloc = GetIt.instance<AddressTileBloc>();

  @override
  void dispose() {
    _bloc.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Форматирование считаем по реальному масштабу пользователя, а отрисовку
    // текста клампим (см. ниже): высота ячейки фиксирована
    // (AppTokens.cellHeight), поэтому две строки (12 + gap + 14) при
    // произвольном масштабе в неё не поместятся.
    final textScaleFactor = MediaQuery.textScalerOf(context).scale(1);

    return SizedBox(
      height: AppTokens.cellHeight,
      child: ColoredBox(
        color: AppTokens.surface,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppTokens.horizontalPadding,
          ),
          child: Row(
            children: [
              Expanded(
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.6,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.network,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1,
                          color: AppTokens.textSecondary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: AppTokens.verticalGap),
                      Text(
                        formatAddressForCell(widget.address, textScaleFactor),
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1,
                          color: AppTokens.textPrimary,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppTokens.gapTextIcon),
              SizedBox.square(
                dimension: AppTokens.tapTarget,
                child: BlocBuilder<AddressTileBloc, AddressTileState>(
                  bloc: _bloc,
                  builder: (context, state) {
                    return IconButton(
                      onPressed: () => _bloc.add(CopyTapped(widget.address)),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints.tightFor(
                        width: AppTokens.tapTarget,
                        height: AppTokens.tapTarget,
                      ),
                      iconSize: AppTokens.iconSize,
                      icon: Icon(
                        _iconFor(state),
                        size: AppTokens.iconSize,
                        color: _colorFor(state),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  IconData _iconFor(AddressTileState state) {
    if (state.error != null) {
      return Icons.error_outline;
    }

    if (state.copied) {
      return Icons.check;
    }

    return Icons.copy;
  }

  Color _colorFor(AddressTileState state) {
    if (state.error != null) {
      return AppTokens.danger;
    }

    if (state.copied) {
      return AppTokens.success;
    }

    return AppTokens.textSecondary;
  }
}
