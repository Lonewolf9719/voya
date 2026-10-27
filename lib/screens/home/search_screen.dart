import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/search_provider.dart';
import '../../services/search_service.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});
  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  String? _origin;
  String? _destination;
  DateTime _travelDate = DateTime.now().add(const Duration(days: 1));
  int _passengers = 1;

  List<Map<String, dynamic>> _recentSearches = [];

  @override
  void initState() {
    super.initState();
    _loadRecentSearches();
  }

  Future<void> _loadRecentSearches() async {
    final searches = await SearchService().getSearchHistory();
    if (mounted) setState(() => _recentSearches = searches);
  }

  void _search() {
    if (_origin == null || _destination == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select origin and destination')),
      );
      return;
    }
    if (_origin == _destination) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Origin and destination cannot be the same')),
      );
      return;
    }

    ref.read(searchQueryProvider.notifier).state = SearchQuery(
      origin: _origin!,
      destination: _destination!,
      travelDate: _travelDate,
      passengers: _passengers,
    );

    context.push('/results');
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _travelDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 90)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(primary: VoyaTheme.primary),
        ),
        child: child!,
      ),
    );
    if (picked != null) setState(() => _travelDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileNotifierProvider).valueOrNull;
    final formattedDate = DateFormat('EEE, d MMM yyyy').format(_travelDate);

    return Scaffold(
      backgroundColor: VoyaTheme.surface,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 200,
            pinned: true,
            backgroundColor: VoyaTheme.primary,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [VoyaTheme.primary, VoyaTheme.primaryDark],
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 60, 24, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Hello, ${profile?.displayName.split(' ').first ?? 'Traveller'} 👋',
                        style: const TextStyle(
                          color: Colors.white70, fontSize: 14),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Where are you going?',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          SliverToBoxAdapter(
            child: Transform.translate(
              offset: const Offset(0, -24),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Card(
                  elevation: 4,
                  shadowColor: Colors.black.withOpacity(0.1),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20)),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        // Origin
                        _CityPicker(
                          label: 'From',
                          value: _origin,
                          icon: Icons.radio_button_checked,
                          iconColor: VoyaTheme.primary,
                          onChanged: (v) => setState(() => _origin = v),
                        ),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Divider(height: 1),
                        ),
                        // Swap button row
                        Row(
                          children: [
                            Expanded(
                              child: _CityPicker(
                                label: 'To',
                                value: _destination,
                                icon: Icons.location_on_rounded,
                                iconColor: VoyaTheme.accent,
                                onChanged: (v) => setState(() => _destination = v),
                              ),
                            ),
                            _SwapButton(
                              onTap: () => setState(() {
                                final tmp = _origin;
                                _origin = _destination;
                                _destination = tmp;
                              }),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        // Date + passengers
                        Row(
                          children: [
                            Expanded(
                              child: _InfoChip(
                                icon: Icons.calendar_today_rounded,
                                label: 'Date',
                                value: formattedDate,
                                onTap: _pickDate,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _InfoChip(
                                icon: Icons.people_rounded,
                                label: 'Passengers',
                                value: '$_passengers passenger${_passengers > 1 ? 's' : ''}',
                                onTap: _pickPassengers,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        SizedBox(
                          width: double.infinity,
                          height: 52,
                          child: ElevatedButton.icon(
                            onPressed: _search,
                            icon: const Icon(Icons.search_rounded),
                            label: const Text('Search Buses'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Popular routes
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text('Popular Routes',
                  style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: VoyaTheme.textPrimary)),
            ),
          ),
          SliverList(
            delegate: SliverChildListDelegate([
              _popularRoutes(),
              const SizedBox(height: 100),
            ]),
          ),
        ],
      ),
    );
  }

  Widget _popularRoutes() {
    final routes = [
      {'from': 'Lusaka', 'to': 'Livingstone'},
      {'from': 'Lusaka', 'to': 'Ndola'},
      {'from': 'Lusaka', 'to': 'Chipata'},
      {'from': 'Kitwe', 'to': 'Lusaka'},
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: routes.map((r) {
          return GestureDetector(
            onTap: () {
              setState(() {
                _origin = r['from'];
                _destination = r['to'];
              });
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: VoyaTheme.divider),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(r['from']!,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w500)),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6),
                    child: Icon(Icons.arrow_forward, size: 14,
                        color: VoyaTheme.textSecondary),
                  ),
                  Text(r['to']!,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w500)),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  void _pickPassengers() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Number of passengers',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            const SizedBox(height: 16),
            ...List.generate(
              6,
              (i) => ListTile(
                title: Text('${i + 1} passenger${i > 0 ? 's' : ''}'),
                trailing: _passengers == i + 1
                    ? const Icon(Icons.check, color: VoyaTheme.primary)
                    : null,
                onTap: () {
                  setState(() => _passengers = i + 1);
                  Navigator.pop(ctx);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CityPicker extends StatelessWidget {
  final String label;
  final String? value;
  final IconData icon;
  final Color iconColor;
  final ValueChanged<String?> onChanged;

  const _CityPicker({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconColor,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: () => _showCityPicker(context),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, color: iconColor, size: 20),
            const SizedBox(width: 12),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label,
                    style: const TextStyle(
                        fontSize: 11, color: VoyaTheme.textSecondary)),
                const SizedBox(height: 2),
                Text(
                  value ?? 'Select city',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color:
                        value != null ? VoyaTheme.textPrimary : VoyaTheme.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showCityPicker(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        String query = '';
        return StatefulBuilder(
          builder: (ctx, setS) => DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.6,
            maxChildSize: 0.9,
            builder: (_, ctrl) => Column(
              children: [
                const SizedBox(height: 8),
                Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: VoyaTheme.divider,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: TextField(
                    autofocus: true,
                    decoration: InputDecoration(
                      hintText: 'Search city...',
                      prefixIcon: const Icon(Icons.search),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onChanged: (v) => setS(() => query = v.toLowerCase()),
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: ctrl,
                    children: AppConstants.zambianCities
                        .where((c) => c.toLowerCase().contains(query))
                        .map((c) => ListTile(
                              leading: const Icon(Icons.location_city_rounded,
                                  color: VoyaTheme.primary),
                              title: Text(c),
                              onTap: () {
                                onChanged(c);
                                Navigator.pop(ctx);
                              },
                            ))
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _SwapButton extends StatelessWidget {
  final VoidCallback onTap;
  const _SwapButton({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(left: 8),
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: VoyaTheme.primary.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.swap_vert_rounded,
            color: VoyaTheme.primary, size: 20),
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  const _InfoChip({
    required this.icon,
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: VoyaTheme.surface,
          border: Border.all(color: VoyaTheme.divider),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Icon(icon, size: 16, color: VoyaTheme.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label,
                      style: const TextStyle(
                          fontSize: 10, color: VoyaTheme.textSecondary)),
                  Text(value,
                      style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
