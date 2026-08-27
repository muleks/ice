import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:farm_gate_app/providers/providers.dart';
import 'package:farm_gate_app/services/remote_server_service.dart';
import 'package:farm_gate_app/services/sync_controller.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final TextEditingController _serverUrlController = TextEditingController();
  bool _isLoading = true;
  bool _isSaving = false;
  bool _autoSyncEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  @override
  void dispose() {
    _serverUrlController.dispose();
    super.dispose();
  }

  Future<void> _loadSettings() async {
    final remote = RemoteServerService();
    final prefs = await SharedPreferences.getInstance();
    final baseUrl = await remote.getBaseUrl();
    final autoSync = prefs.getBool('auto_sync_enabled') ?? true;

    if (!mounted) return;
    setState(() {
      _serverUrlController.text = baseUrl;
      _autoSyncEnabled = autoSync;
      _isLoading = false;
    });
  }

  Future<void> _saveServerUrl() async {
    final url = _serverUrlController.text.trim();
    if (url.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Server URL cannot be empty'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      await RemoteServerService().setBaseUrl(url);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Server URL saved'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to save URL: $e'),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _toggleAutoSync(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('auto_sync_enabled', value);
    ref.read(autoSyncEnabledProvider.notifier).state = value;
    if (!mounted) return;
    setState(() => _autoSyncEnabled = value);
  }

  Future<void> _logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('current_farmer_id');
    ref.read(currentFarmerIdProvider.notifier).state = null;
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Logged out successfully'),
        backgroundColor: Colors.green,
      ),
    );
    Navigator.pushNamedAndRemoveUntil(context, '/login', (route) => false);
  }

  Future<void> _syncNow() async {
    try {
      await ref.read(syncControllerProvider).runImmediateSync();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Manual sync triggered'),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Unable to run manual sync: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentFarmerAsync = ref.watch(currentFarmerProvider);
    final serverAvailable = ref.watch(serverAvailableProvider);
    final pendingSyncCount = ref.watch(pendingSyncCountProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        backgroundColor: Colors.green.shade700,
        foregroundColor: Colors.white,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Padding(
              padding: const EdgeInsets.all(16),
              child: ListView(
                children: [
                  currentFarmerAsync.when(
                    data: (farmer) {
                      if (farmer == null) {
                        return const ListTile(
                          leading: Icon(Icons.person_off, color: Colors.grey),
                          title: Text('Not logged in'),
                          subtitle: Text('Please login to access farmer account features.'),
                        );
                      }
                      return ListTile(
                        leading: const Icon(Icons.person, color: Colors.green),
                        title: Text(farmer.name),
                        subtitle: Text('${farmer.phone} • ${farmer.nationalId}'),
                      );
                    },
                    loading: () => const ListTile(
                      leading: CircularProgressIndicator(),
                      title: Text('Loading Farmer...'),
                    ),
                    error: (error, stack) => ListTile(
                      leading: const Icon(Icons.error, color: Colors.red),
                      title: const Text('Unable to load current farmer'),
                      subtitle: Text(error.toString()),
                    ),
                  ),
                  currentFarmerAsync.when(
                    data: (farmer) => farmer == null
                        ? const SizedBox.shrink()
                        : Column(
                            children: [
                              ListTile(
                                leading: const Icon(Icons.badge_outlined),
                                title: const Text('Farmer ID'),
                                subtitle: Text(farmer.serverId ?? 'Unavailable'),
                              ),
                            ],
                          ),
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                  const SizedBox(height: 24),
                  Text('Sync Settings', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    title: const Text('Auto Sync'),
                    subtitle: const Text('Enable periodic background sync of pending items'),
                    value: _autoSyncEnabled,
                    onChanged: _toggleAutoSync,
                    secondary: const Icon(Icons.sync),
                  ),
                  ListTile(
                    leading: Icon(
                      serverAvailable ? Icons.cloud_done : Icons.cloud_off,
                      color: serverAvailable ? Colors.green : Colors.red,
                    ),
                    title: const Text('Server connectivity'),
                    subtitle: Text(serverAvailable ? 'Server is reachable' : 'Server is offline'),
                    trailing: ElevatedButton(
                      onPressed: _syncNow,
                      style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                      child: const Text('Sync Now'),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.history_toggle_off, color: Colors.orange),
                    title: const Text('Pending sync queue'),
                    subtitle: Text('$pendingSyncCount items waiting to sync'),
                  ),
                  const SizedBox(height: 24),
                  Text('Server Configuration', style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _serverUrlController,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'Server Base URL',
                      hintText: 'http://127.0.0.1:8080',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  ElevatedButton.icon(
                    onPressed: _isSaving ? null : _saveServerUrl,
                    icon: const Icon(Icons.save),
                    label: const Text('Save Server URL'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton.icon(
                    onPressed: _logout,
                    icon: const Icon(Icons.logout),
                    label: const Text('Logout Farmer'),
                    style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                  ),
                  
                ],
              ),
            ),
    );
  }
}
