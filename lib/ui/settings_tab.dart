import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import 'dynamic_island_page.dart';
import 'glass.dart';
import 'login_page.dart';
import 'recap_page.dart';

class SettingsTab extends StatelessWidget {
  const SettingsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 110),
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 14),
            child: Text(
              'Pengaturan',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
          ),
          GlassBox(
            radius: 18,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.history_rounded),
                  title: const Text('Riwayat',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const HistoryPage()),
                  ),
                ),
                const Divider(height: 1, color: Colors.white12),
                ListTile(
                  leading: const Icon(Icons.bar_chart_rounded),
                  title: const Text('Statistik dan recap',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const RecapPage()),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassBox(
            radius: 18,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.layers_rounded,
                      color: Color(0xFFA78BFA)),
                  title: const Text('Dynamic Island',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('Preset aktif: ${s.islandPreset}',
                      style:
                          const TextStyle(fontSize: 12, color: Colors.white60)),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const DynamicIslandSettingsPage()),
                  ),
                ),
                const Divider(height: 1, color: Colors.white12),
                SwitchListTile(
                  secondary: const Icon(Icons.blur_on_rounded),
                  title: const Text('Efek Kaca (Liquid Glass)',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  value: s.liquidGlass,
                  onChanged: s.setLiquidGlass,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          GlassBox(
            radius: 18,
            child: ListTile(
              leading: const Icon(Icons.person_outline_rounded),
              title: Text(s.userEmail ?? 'Mode Tamu (Belum Login)',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: const Text('Akun Mokalanc',
                  style: TextStyle(fontSize: 12, color: Colors.white60)),
              trailing: GlassBox(
                radius: 12,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: GestureDetector(
                  onTap: () async {
                    await s.signOut();
                    if (!context.mounted) return;
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(builder: (_) => const LoginPage()),
                    );
                  },
                  child: Text(
                    s.loggedIn ? 'Keluar' : 'Masuk',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
