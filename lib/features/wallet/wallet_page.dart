import 'package:flutter/material.dart';
import 'package:get_it/get_it.dart';

import 'package:wallet_test/core/dev_stubs/in_memory_address_repository.dart';
import 'package:wallet_test/core/theme/app_tokens.dart';
import 'package:wallet_test/features/address/address_repository.dart';
import 'package:wallet_test/features/address/address_tile.dart';

class WalletPage extends StatefulWidget {
  const WalletPage({super.key});

  @override
  State<WalletPage> createState() => _WalletPageState();
}

class _WalletPageState extends State<WalletPage> {
  static const _accounts = <({String network, String address})>[
    (
      network: 'Ethereum',
      address: '0x1234567890abcdef1234567890abcdef12345678',
    ),
    (
      network: 'Polygon',
      address: '0xabcdef0123456789abcdef0123456789abcdef01',
    ),
    (
      network: 'Solana',
      address: '7Nq2xLm4Kd8PfR1vTsYbGh3Wj9Ua6Ce5Zo0Xi2Ml4Bn',
    ),
    (
      network: 'Test net',
      address: '0x1234',
    ),
  ];

  bool _largeText = false;

  /// Тумблер ошибки есть только с dev-стабом репозитория: он нужен, чтобы
  /// показать error state руками, в боевой реализации его не будет.
  InMemoryAddressRepository? get _devRepository {
    final repository = GetIt.instance<IAddressRepository>();

    return repository is InMemoryAddressRepository ? repository : null;
  }

  @override
  Widget build(BuildContext context) {
    final devRepository = _devRepository;

    return Scaffold(
      backgroundColor: AppTokens.surfaceSecondary,
      appBar: AppBar(
        backgroundColor: AppTokens.surface,
        foregroundColor: AppTokens.textPrimary,
        title: const Text('Wallet'),
        actions: [
          IconButton(
            tooltip: 'Text scale',
            onPressed: () => setState(() => _largeText = !_largeText),
            icon: Icon(
              _largeText ? Icons.text_decrease : Icons.text_increase,
              color: _largeText ? AppTokens.success : AppTokens.textSecondary,
            ),
          ),
          if (devRepository != null)
            IconButton(
              tooltip: 'Fail copy',
              onPressed: () => setState(
                () => devRepository.shouldFail = !devRepository.shouldFail,
              ),
              icon: Icon(
                Icons.error_outline,
                color: devRepository.shouldFail
                    ? AppTokens.danger
                    : AppTokens.textSecondary,
              ),
            ),
        ],
      ),
      body: MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(_largeText ? 2 : 1),
        ),
        child: ListView.separated(
          padding: const EdgeInsets.symmetric(vertical: AppTokens.verticalGap),
          itemCount: _accounts.length,
          separatorBuilder: (context, index) => const Divider(
            height: 1,
            thickness: 1,
            color: AppTokens.border,
          ),
          itemBuilder: (context, index) {
            final account = _accounts[index];

            return AddressTile(
              address: account.address,
              network: account.network,
            );
          },
        ),
      ),
    );
  }
}
