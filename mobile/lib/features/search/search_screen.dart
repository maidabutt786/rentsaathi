import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/constants.dart';
import '../../core/env.dart';
import '../../core/search_intent.dart';
import '../../core/theme.dart';
import '../../models/listing.dart';
import '../../providers/services.dart';
import '../../providers/session.dart';
import '../../services/auth_service.dart';
import '../../widgets/listing_card.dart';
import '../../widgets/states.dart';
import 'search_filters.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _keyword = TextEditingController();
  SearchFilters _filters = const SearchFilters();
  List<Listing> _items = const [];
  bool _loading = true;
  bool _map = false;
  String _error = '';
  bool _sendingVerification = false;
  int _visible = 12;

  @override
  void initState() {
    super.initState();
    final intent = pendingSearch.value;
    if (intent != null) {
      _filters = intent;
      _keyword.text = intent.keyword;
      pendingSearch.value = null;
    }
    _load();
  }

  @override
  void dispose() {
    _keyword.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = '';
    });
    try {
      final items = await ref.read(listingServiceProvider).search(
            keyword: _filters.keyword,
            minPrice: _filters.minPrice,
            maxPrice: _filters.maxPrice,
            roomType: _filters.roomType,
            genderRule: _filters.genderRule,
            universityId: _filters.universityId,
            maxDistance: _filters.maxDistance,
            sort: _filters.sort,
          );
      if (!mounted) return;
      setState(() {
        _items = items;
        _visible = 12;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = 'Check your connection. Offline mode shows the last saved results when available.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _openFilters() async {
    final min = TextEditingController(text: _filters.minPrice?.toStringAsFixed(0) ?? '');
    final max = TextEditingController(text: _filters.maxPrice?.toStringAsFixed(0) ?? '');
    final distance = TextEditingController(text: _filters.maxDistance?.toStringAsFixed(0) ?? '');
    var roomType = _filters.roomType;
    var genderRule = _filters.genderRule;
    var universityId = _filters.universityId;
    var sort = _filters.sort;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setSheet) => Padding(
          padding: EdgeInsets.fromLTRB(20, 20, 20, MediaQuery.of(context).viewInsets.bottom + 20),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(child: Text('Filters', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800))),
                    TextButton(
                      onPressed: () {
                        min.clear();
                        max.clear();
                        distance.clear();
                        setSheet(() {
                          roomType = '';
                          genderRule = '';
                          universityId = '';
                          sort = 'newest';
                        });
                      },
                      child: const Text('Clear'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(child: TextField(controller: min, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Min rent'))),
                    const SizedBox(width: 10),
                    Expanded(child: TextField(controller: max, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Max rent'))),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: roomType.isEmpty ? null : roomType,
                  decoration: const InputDecoration(labelText: 'Room type'),
                  items: roomTypes.entries.map((entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value))).toList(),
                  onChanged: (value) => setSheet(() => roomType = value ?? ''),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: genderRule.isEmpty ? null : genderRule,
                  decoration: const InputDecoration(labelText: 'Who can rent'),
                  items: genderRules.entries.map((entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value))).toList(),
                  onChanged: (value) => setSheet(() => genderRule = value ?? ''),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: universityId.isEmpty ? null : universityId,
                  decoration: const InputDecoration(labelText: 'University'),
                  items: universities.map((uni) => DropdownMenuItem(value: uni['id'], child: Text(uni['name']!))).toList(),
                  onChanged: (value) => setSheet(() => universityId = value ?? ''),
                ),
                const SizedBox(height: 12),
                TextField(controller: distance, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Max distance from campus (km)')),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: sort,
                  decoration: const InputDecoration(labelText: 'Sort by'),
                  items: sortOptions.entries.map((entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value))).toList(),
                  onChanged: (value) => setSheet(() => sort = value ?? 'newest'),
                ),
                const SizedBox(height: 18),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      _filters = SearchFilters(
                        keyword: _keyword.text.trim(),
                        minPrice: double.tryParse(min.text.trim()),
                        maxPrice: double.tryParse(max.text.trim()),
                        roomType: roomType,
                        genderRule: genderRule,
                        universityId: universityId,
                        maxDistance: double.tryParse(distance.text.trim()),
                        sort: sort,
                      );
                    });
                    Navigator.pop(context);
                    _load();
                  },
                  child: const Text('Show results'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    min.dispose();
    max.dispose();
    distance.dispose();
  }

  Future<void> _saveSearch() async {
    final uid = session.user?.uid;
    if (uid == null) return;
    await ref.read(savedSearchServiceProvider).save(uid, _filters.toMap());
    await session.refresh();
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Search saved. Open it from your profile.')));
  }

  Future<void> _resendVerification() async {
    setState(() => _sendingVerification = true);
    try {
      await AuthService().resendVerification();
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Verification email sent.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(friendlyAuthError(error))));
    } finally {
      if (mounted) setState(() => _sendingVerification = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final verified = AuthService().currentUser?.emailVerified ?? false;
    final markers = _items
        .where((listing) => listing.lat != 0 && listing.lng != 0)
        .map((listing) => Marker(
              markerId: MarkerId(listing.id),
              position: LatLng(listing.lat, listing.lng),
              infoWindow: InfoWindow(title: listing.title, snippet: 'Rs ${listing.price.toStringAsFixed(0)}'),
              onTap: () => context.push('/listings/${listing.id}'),
            ))
        .toSet();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Find a room'),
        actions: [
          IconButton(
            tooltip: _map ? 'Show list' : 'Show map',
            onPressed: () => setState(() => _map = !_map),
            icon: Icon(_map ? Icons.view_list_outlined : Icons.map_outlined),
          ),
          IconButton(tooltip: 'Save this search', onPressed: _saveSearch, icon: const Icon(Icons.bookmark_add_outlined)),
        ],
      ),
      body: Column(
        children: [
          if (!verified)
            VerifyEmailBanner(onResend: _resendVerification, sending: _sendingVerification),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _keyword,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (value) {
                      setState(() => _filters = _filters.copyWith(keyword: value.trim()));
                      _load();
                    },
                    decoration: InputDecoration(
                      hintText: 'Search area, city or facility',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _filters.keyword.isEmpty
                          ? null
                          : IconButton(
                              onPressed: () {
                                _keyword.clear();
                                setState(() => _filters = _filters.copyWith(keyword: ''));
                                _load();
                              },
                              icon: const Icon(Icons.close),
                            ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: _openFilters,
                  style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 14), minimumSize: const Size(48, 52)),
                  child: const Icon(Icons.tune),
                ),
              ],
            ),
          ),
          Expanded(child: _body(markers)),
        ],
      ),
    );
  }

  Widget _body(Set<Marker> markers) {
    if (_loading) return const LoadingList();
    if (_error.isNotEmpty) return ErrorState(message: _error, onRetry: _load);
    if (_items.isEmpty) {
      return EmptyState(
        icon: Icons.search_off_rounded,
        title: 'No rooms match yet',
        body: 'Try a wider price range or remove a filter.',
        action: OutlinedButton(onPressed: _openFilters, child: const Text('Change filters')),
      );
    }
    if (_map) {
      if (googleMapsKey.isEmpty) {
        return const EmptyState(
          icon: Icons.map_outlined,
          title: 'Map key not set',
          body: 'Run the app with --dart-define=GOOGLE_MAPS_API_KEY=... to see the map. The list view works without it.',
        );
      }
      return GoogleMap(
        initialCameraPosition: CameraPosition(
          target: LatLng(_items.first.lat == 0 ? 32.5731 : _items.first.lat, _items.first.lng == 0 ? 74.0789 : _items.first.lng),
          zoom: 12,
        ),
        markers: markers,
        myLocationButtonEnabled: false,
      );
    }
    final shown = _items.take(_visible).toList();
    final hasMore = shown.length < _items.length;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: shown.length + 1 + (hasMore ? 1 : 0),
        separatorBuilder: (_, __) => const SizedBox(height: 10),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('${_items.length} active listings · pull down to refresh', style: const TextStyle(color: muted, fontSize: 11)),
            );
          }
          if (index == shown.length + 1) {
            return OutlinedButton(
              onPressed: () => setState(() => _visible += 12),
              child: const Text('Load more rooms'),
            );
          }
          final listing = shown[index - 1];
          return ListingCard(listing: listing, onTap: () => context.push('/listings/${listing.id}'));
        },
      ),
    );
  }
}
