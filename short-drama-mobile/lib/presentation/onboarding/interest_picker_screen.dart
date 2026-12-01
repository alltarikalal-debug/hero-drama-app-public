import 'package:flutter/material.dart';
import 'package:sizer/sizer.dart';

import '../../models/drama/catalogue_facets.dart';
import '../../services/drama/drama_service.dart';
import '../../services/interest_prefs.dart';

/// First-run interests: what a new viewer likes, so Discover is not generic on
/// day one. Always skippable, and it never blocks the catalogue: skipping or
/// closing it marks it done and lands straight on Discover.
///
/// The country step only appears when the catalogue really holds more than one
/// country; a single-value list would be decoration, not a choice.
class InterestPickerScreen extends StatefulWidget {
  const InterestPickerScreen({super.key, this.facetsOverride});

  /// Test seam: when given, the screen skips the catalogue call.
  final CatalogueFacets? facetsOverride;

  @override
  State<InterestPickerScreen> createState() => _InterestPickerScreenState();
}

class _InterestPickerScreenState extends State<InterestPickerScreen> {
  CatalogueFacets? _facets;
  final Set<String> _genres = {};
  String? _country;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final o = widget.facetsOverride;
    if (o != null) {
      _facets = o;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    final f = await DramaService.instance.fetchCatalogueFacets();
    if (!mounted) return;
    setState(() => _facets = f);
  }

  Future<void> _finish({bool skip = false}) async {
    if (_saving) return;
    setState(() => _saving = true);
    if (skip) {
      await InterestPrefs.skip();
    } else {
      await InterestPrefs.save(
          genres: _genres.toList(), country: _country);
    }
    if (!mounted) return;
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final f = _facets;
    return Scaffold(
      backgroundColor: const Color(0xFF12060A),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(5.w, 2.h, 3.w, 0),
              child: Row(
                children: [
                  Expanded(
                    child: Text('What do you like?',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 18.sp,
                            fontWeight: FontWeight.w800)),
                  ),
                  TextButton(
                    key: const Key('interests_skip'),
                    onPressed: () => _finish(skip: true),
                    child: const Text('Skip', style: TextStyle(color: Colors.white70)),
                  ),
                ],
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(5.w, 0, 5.w, 1.h),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Pick a few genres and your shows come first on Discover.',
                    style: TextStyle(color: Colors.white60, fontSize: 11.sp)),
              ),
            ),
            Expanded(
              child: f == null
                  ? const Center(
                      child: CircularProgressIndicator(color: Color(0xFFE8C65A)))
                  : ListView(
                      padding: EdgeInsets.symmetric(horizontal: 5.w),
                      children: [
                        SizedBox(height: 1.h),
                        Text('Genres',
                            style: TextStyle(
                                color: const Color(0xFFE8C65A),
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w700)),
                        SizedBox(height: 1.h),
                        Wrap(
                          key: const Key('interest_genres'),
                          spacing: 2.w,
                          runSpacing: 1.h,
                          children: [
                            for (final g in f.genres)
                              ChoiceChip(
                                label: Text(g.name),
                                selected: _genres.contains(g.id),
                                onSelected: (on) => setState(() {
                                  if (on) {
                                    _genres.add(g.id);
                                  } else {
                                    _genres.remove(g.id);
                                  }
                                }),
                              ),
                          ],
                        ),
                        if (f.countries.length > 1) ...[
                          SizedBox(height: 2.h),
                          Text('Country',
                              style: TextStyle(
                                  color: const Color(0xFFE8C65A),
                                  fontSize: 12.sp,
                                  fontWeight: FontWeight.w700)),
                          SizedBox(height: 1.h),
                          Wrap(
                            key: const Key('interest_countries'),
                            spacing: 2.w,
                            runSpacing: 1.h,
                            children: [
                              for (final c in f.countries)
                                ChoiceChip(
                                  label: Text(c.toUpperCase()),
                                  selected: _country == c,
                                  onSelected: (on) => setState(
                                      () => _country = on ? c : null),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(5.w, 1.h, 5.w, 2.h),
              child: SizedBox(
                width: double.infinity,
                height: 6.5.h,
                child: ElevatedButton(
                  key: const Key('interests_continue'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFE8C65A),
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  onPressed: _saving ? null : () => _finish(),
                  child: Text(
                      _genres.isEmpty ? 'Continue' : 'Continue with ${_genres.length}',
                      style: const TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
