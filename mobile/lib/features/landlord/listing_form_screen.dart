import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants.dart';
import '../../core/env.dart';
import '../../core/theme.dart';
import '../../core/validators.dart';
import '../../models/listing.dart';
import '../../providers/services.dart';
import '../../providers/session.dart';
import '../../services/firebase_refs.dart';
import '../../widgets/ai_trust.dart';
import '../../widgets/states.dart';

class ListingFormScreen extends ConsumerStatefulWidget {
  const ListingFormScreen({super.key, this.listingId});

  final String? listingId;

  @override
  ConsumerState<ListingFormScreen> createState() => _ListingFormScreenState();
}

class _ListingFormScreenState extends ConsumerState<ListingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _price = TextEditingController();
  final _area = TextEditingController();
  final _city = TextEditingController(text: 'Gujrat');
  final _address = TextEditingController();
  final _lat = TextEditingController();
  final _lng = TextEditingController();
  final _distance = TextEditingController(text: '2');
  final _phone = TextEditingController();

  String _roomType = 'single';
  String _genderRule = 'any';
  String _universityId = 'ug-gujrat';
  String _status = 'active';
  final Set<String> _facilities = {};
  final List<XFile> _picked = [];
  List<String> _images = [];
  AiAnalysis? _preview;
  bool _loading = true;
  bool _saving = false;
  bool _checking = false;
  bool _uploading = false;
  String _progress = '';
  String _error = '';

  bool get _editing => widget.listingId != null;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _price.dispose();
    _area.dispose();
    _city.dispose();
    _address.dispose();
    _lat.dispose();
    _lng.dispose();
    _distance.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!_editing) {
      _loading = false;
      return;
    }
    try {
      final listing = await ref.read(listingServiceProvider).fetchById(widget.listingId!);
      if (listing == null) throw Exception('Listing not found.');
      _title.text = listing.title;
      _description.text = listing.description;
      _price.text = listing.price.toStringAsFixed(0);
      _area.text = listing.areaSqft.toStringAsFixed(0);
      _city.text = listing.city;
      _address.text = listing.address;
      _lat.text = listing.lat.toString();
      _lng.text = listing.lng.toString();
      _distance.text = listing.distanceToUniversityKm.toString();
      _phone.text = listing.ownerPhone;
      _roomType = listing.roomType;
      _genderRule = listing.genderRule;
      _universityId = listing.universityId;
      _status = listing.status == 'active' ? 'active' : 'paused';
      _facilities.addAll(listing.facilities);
      _images = [...listing.images];
    } catch (error) {
      _error = error.toString();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickImages() async {
    final remaining = 10 - _images.length - _picked.length;
    if (remaining <= 0) {
      setState(() => _error = 'You can add up to 10 photos.');
      return;
    }
    final files = await ImagePicker().pickMultiImage(imageQuality: 70, maxWidth: 1600);
    if (files.isEmpty) return;
    setState(() {
      _picked.addAll(files.take(remaining));
      _error = '';
      _preview = null;
    });
  }

  Future<void> _uploadPicked() async {
    if (_picked.isEmpty) return;
    final uid = session.user?.uid;
    if (uid == null) throw Exception('Sign in again.');
    setState(() {
      _uploading = true;
      _progress = 'Uploading photos…';
    });
    try {
      final urls = await ref.read(listingServiceProvider).uploadImages(
            List<XFile>.from(_picked),
            uid,
            onProgress: (done, total) => setState(() => _progress = 'Uploading $done of $total…'),
          );
      _images = [..._images, ...urls];
      _picked.clear();
      setState(() => _progress = '${_images.length} photo(s) ready.');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _checkPhotos() async {
    setState(() {
      _checking = true;
      _error = '';
    });
    try {
      await _uploadPicked();
      if (_images.length < 3) throw Exception('Add at least 3 photos before checking.');
      final analysis = await ref.read(listingServiceProvider).analyzeImages(
            imageUrls: _images,
            metadata: {'title': _title.text.trim(), 'city': _city.text.trim()},
          );
      setState(() => _preview = analysis);
      if (mounted) {
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (context) => Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(context).viewInsets.bottom + 24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Photo check result', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 10),
                  AiTrustCard(ai: analysis, images: _images),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
                ],
              ),
            ),
          ),
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _pickOnMap() async {
    if (googleMapsKey.isEmpty) {
      setState(() => _error = 'Map picker needs GOOGLE_MAPS_API_KEY. Type the latitude and longitude instead.');
      return;
    }
    final initial = LatLng(double.tryParse(_lat.text) ?? 32.5731, double.tryParse(_lng.text) ?? 74.0789);
    var chosen = initial;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialog) => AlertDialog(
          title: const Text('Tap the room location'),
          content: SizedBox(
            width: 320,
            height: 320,
            child: GoogleMap(
              initialCameraPosition: CameraPosition(target: initial, zoom: 14),
              markers: {Marker(markerId: const MarkerId('pin'), position: chosen)},
              onTap: (point) => setDialog(() => chosen = point),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Use this pin')),
          ],
        ),
      ),
    );
    if (ok == true) {
      setState(() {
        _lat.text = chosen.latitude.toStringAsFixed(6);
        _lng.text = chosen.longitude.toStringAsFixed(6);
      });
    }
  }

  Future<void> _useCurrentLocation() async {
    try {
      final service = await Geolocator.isLocationServiceEnabled();
      if (!service) throw Exception('Turn on location services.');
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw Exception('Location permission was denied. Type the coordinates instead.');
      }
      final position = await Geolocator.getCurrentPosition();
      setState(() {
        _lat.text = position.latitude.toStringAsFixed(6);
        _lng.text = position.longitude.toStringAsFixed(6);
      });
    } catch (error) {
      setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    }
  }

  Future<void> _submit() async {
    setState(() => _error = '');
    if (!_formKey.currentState!.validate()) return;
    if (_images.length + _picked.length < 3) {
      setState(() => _error = 'Add at least 3 photos.');
      return;
    }
    if (_images.length + _picked.length > 10) {
      setState(() => _error = 'Use 10 photos or fewer.');
      return;
    }
    final profile = session.profile;
    if (profile == null) return;
    final latitude = double.tryParse(_lat.text.trim()) ?? 0;
    final longitude = double.tryParse(_lng.text.trim()) ?? 0;
    if (latitude == 0 || longitude == 0) {
      setState(() => _error = 'Add the room location (map pin or coordinates).');
      return;
    }
    setState(() => _saving = true);
    try {
      await _uploadPicked();
      final payload = {
        'title': _title.text.trim(),
        'description': _description.text.trim(),
        'price': double.parse(_price.text.trim()),
        'areaSqft': double.parse(_area.text.trim()),
        'roomType': _roomType,
        'genderRule': _genderRule,
        'facilities': _facilities.toList(),
        'city': _city.text.trim(),
        'address': _address.text.trim(),
        'location': {'lat': latitude, 'lng': longitude},
        'distanceToUniversityKm': double.tryParse(_distance.text.trim()) ?? 0,
        'universityId': _universityId,
        'images': _images,
        'status': _status,
        'ownerName': profile.name,
        'ownerPhone': normalizePhone(_phone.text),
      };
      if (_editing) {
        await ref.read(listingServiceProvider).updateListing(widget.listingId!, payload);
        if (_picked.isNotEmpty || _preview != null) {
          await ref.read(listingServiceProvider).rerunAnalysis(widget.listingId!);
        }
      } else {
        final id = await ref.read(listingServiceProvider).createListing(Listing(
              id: '',
              ownerId: profile.uid,
              title: _title.text,
              description: _description.text,
              price: double.parse(_price.text.trim()),
              areaSqft: double.parse(_area.text.trim()),
              roomType: _roomType,
              genderRule: _genderRule,
              city: _city.text.trim(),
              address: _address.text.trim(),
              lat: latitude,
              lng: longitude,
              images: _images,
              facilities: _facilities.toList(),
              status: _status,
              universityId: _universityId,
              distanceToUniversityKm: double.tryParse(_distance.text.trim()) ?? 0,
              ownerName: profile.name,
              ownerPhone: normalizePhone(_phone.text),
              ownerVerificationStatus: profile.verificationStatus,
            ));
        if (mounted) context.go('/listings/$id');
        return;
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Listing saved. AI analysis runs in the background.')));
        context.pop();
      }
    } catch (error) {
      if (mounted) setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator()));
    final verified = auth.currentUser?.emailVerified ?? false;
    if (!verified) {
      return Scaffold(
        appBar: AppBar(title: const Text('Listing')),
        body: const EmptyState(
          icon: Icons.mark_email_unread_outlined,
          title: 'Verify your email first',
          body: 'You can browse while unverified, but you need a verified email to publish a listing.',
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: Text(_editing ? 'Edit listing' : 'New listing')),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: FilledButton(
            onPressed: _saving || _uploading ? null : _submit,
            child: Text(_saving ? 'Saving…' : (_editing ? 'Save changes' : 'Publish listing')),
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_error.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(color: const Color(0xFFFDECEA), borderRadius: BorderRadius.circular(10)),
                child: Text(_error, style: const TextStyle(color: danger, fontSize: 12)),
              ),
            TextFormField(controller: _title, decoration: const InputDecoration(labelText: 'Title', hintText: 'Bright single room near University of Gujrat'), validator: validateListingTitle),
            const SizedBox(height: 12),
            TextFormField(controller: _description, maxLines: 4, decoration: const InputDecoration(labelText: 'Description', alignLabelWithHint: true), validator: validateDescription),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: TextFormField(controller: _price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Rent per month (Rs)'), validator: validatePrice)),
                const SizedBox(width: 10),
                Expanded(child: TextFormField(controller: _area, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Area (sqft)'), validator: validateArea)),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _roomType,
              decoration: const InputDecoration(labelText: 'Room type'),
              items: roomTypes.entries.map((entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value))).toList(),
              onChanged: (value) => setState(() => _roomType = value ?? 'single'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _genderRule,
              decoration: const InputDecoration(labelText: 'Who can rent'),
              items: genderRules.entries.map((entry) => DropdownMenuItem(value: entry.key, child: Text(entry.value))).toList(),
              onChanged: (value) => setState(() => _genderRule = value ?? 'any'),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: _universityId,
              decoration: const InputDecoration(labelText: 'Nearest university'),
              items: universities.map((uni) => DropdownMenuItem(value: uni['id'], child: Text(uni['name']!))).toList(),
              onChanged: (value) => setState(() => _universityId = value ?? 'ug-gujrat'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: TextFormField(controller: _city, decoration: const InputDecoration(labelText: 'City'), validator: (value) => (value ?? '').trim().isEmpty ? 'Enter the city.' : null)),
                const SizedBox(width: 10),
                Expanded(child: TextFormField(controller: _distance, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Distance from campus (km)'), validator: validateDistance)),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(controller: _address, decoration: const InputDecoration(labelText: 'Address / area'), validator: (value) => (value ?? '').trim().length < 5 ? 'Enter the street or area.' : null),
            const SizedBox(height: 12),
            TextFormField(controller: _phone, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Contact phone (optional)', hintText: '03XXXXXXXXX'), validator: validatePhone),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: TextFormField(controller: _lat, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Latitude'))),
                const SizedBox(width: 10),
                Expanded(child: TextFormField(controller: _lng, keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true), decoration: const InputDecoration(labelText: 'Longitude'))),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(child: OutlinedButton.icon(onPressed: _pickOnMap, icon: const Icon(Icons.map_outlined), label: const Text('Pick on map'))),
                const SizedBox(width: 8),
                Expanded(child: OutlinedButton.icon(onPressed: _useCurrentLocation, icon: const Icon(Icons.my_location), label: const Text('Use my location'))),
              ],
            ),
            const SizedBox(height: 16),
            const Text('Facilities', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: facilityOptions
                  .map((facility) => FilterChip(
                        label: Text(facility, style: const TextStyle(fontSize: 11)),
                        selected: _facilities.contains(facility),
                        onSelected: (selected) => setState(() => selected ? _facilities.add(facility) : _facilities.remove(facility)),
                      ))
                  .toList(),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(child: Text('Photos', style: TextStyle(fontWeight: FontWeight.w700))),
                Text('${_images.length + _picked.length}/10', style: const TextStyle(color: muted, fontSize: 11)),
              ],
            ),
            const SizedBox(height: 6),
            const Text('Add 3 to 10 clear photos. The first photo is the cover.', style: TextStyle(color: muted, fontSize: 11)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ..._images.map((url) => _PhotoTile(url: url, onRemove: () => setState(() => _images.remove(url)))),
                ..._picked.map((file) => _PhotoTile(
                      path: file.path,
                      onRemove: () => setState(() => _picked.remove(file)),
                    )),
                if (_images.length + _picked.length < 10)
                  InkWell(
                    onTap: _uploading ? null : _pickImages,
                    child: Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: line),
                      ),
                      child: const Icon(Icons.add_a_photo_outlined, color: crimson),
                    ),
                  ),
              ],
            ),
            if (_progress.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(_progress, style: const TextStyle(color: brown, fontSize: 11))),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _checking || _uploading ? null : _checkPhotos,
              icon: _checking
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.verified_user_outlined),
              label: Text(_checking ? 'Checking photos…' : 'Check my photos'),
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              value: _status == 'active',
              onChanged: (value) => setState(() => _status = value ? 'active' : 'paused'),
              title: const Text('Listing is active'),
              subtitle: const Text('Paused listings stay hidden from students.'),
              contentPadding: EdgeInsets.zero,
            ),
            const SizedBox(height: 8),
            const Text('By publishing you confirm the photos are yours and the details are true.', style: TextStyle(color: muted, fontSize: 10)),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _PhotoTile extends StatelessWidget {
  const _PhotoTile({this.url, this.path, required this.onRemove});

  final String? url;
  final String? path;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: url != null
              ? Image.network(url!, width: 82, height: 82, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(width: 82, height: 82, color: const Color(0xFFF6ECE7), child: const Icon(Icons.broken_image_outlined)))
              : Image.file(File(path!), width: 82, height: 82, fit: BoxFit.cover),
        ),
        Positioned(
          top: 2,
          right: 2,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
              child: const Icon(Icons.close, color: Colors.white, size: 16),
            ),
          ),
        ),
      ],
    );
  }
}
