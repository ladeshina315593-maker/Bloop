import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../chats/chat_extras.dart' show People;
import '../profile/user_profile_screen.dart';

// Only the middle of a person's area is ever saved,
// never the exact place they are.
class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final _db = FirebaseFirestore.instance;
  final String _me = FirebaseAuth.instance.currentUser!.uid;
  final _people = People();

  late final WebViewController _web;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  Timer? _timer;

  Map<String, dynamic>? _mine;
  Map<String, Map<String, dynamic>> _everyone = {};
  final Map<String, Map<String, dynamic>> _friends = {};
  bool _ready = false;
  bool _centred = false;
  bool _busy = false;
  int _online = 0;
  bool _searching = false;
  final _query = TextEditingController();

  @override
  void initState() {
    super.initState();

    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(const Color(0xFF060A1C))
      ..addJavaScriptChannel('Wayv', onMessageReceived: (message) {
        if (!mounted) return;
        if (message.message == 'ready') {
          _ready = true;
          _push();
        } else {
          _openPerson(message.message);
        }
      })
      ..loadHtmlString(_mapPage, baseUrl: 'https://localhost/');

    _people.addListener(_push);
    // Online status goes stale, so check again now and then
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => _push());
    _load();
  }

  @override
  void dispose() {
    _query.dispose();
    _sub?.cancel();
    _timer?.cancel();
    _people.removeListener(_push);
    _people.dispose();
    super.dispose();
  }

  void _say(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  Future<void> _load() async {
    try {
      final mine = await _db.collection('map').doc(_me).get();
      if (!mounted) return;
      setState(() => _mine = mine.data());
      _push();

      _sub = _db
          .collection('map')
          .where('visibility', isEqualTo: 'everyone')
          .limit(100)
          .snapshots()
          .listen((snapshot) {
        _everyone = {for (final d in snapshot.docs) d.id: d.data()};
        _push();
      }, onError: (e) => _say('Could not load the map: $e'));

      // Friends: people I follow who also follow me
      final following = await _db
          .collection('users')
          .doc(_me)
          .collection('following')
          .get();
      await Future.wait(following.docs.map((friend) async {
        try {
          final doc = await _db.collection('map').doc(friend.id).get();
          final data = doc.data();
          if (data != null) _friends[friend.id] = data;
        } catch (_) {
          // Not a friend of theirs, so not allowed to see them
        }
      }));
      _push();
    } catch (e) {
      _say('Could not load the map: $e');
    }
  }

  // Send the people to the globe
  void _push() {
    if (!mounted || !_ready) return;

    final all = <String, Map<String, dynamic>>{
      ..._everyone,
      ..._friends,
    };
    all.remove(_me);
    final mine = _mine;
    if (mine != null) all[_me] = mine;

    final list = <Map<String, dynamic>>[];
    var online = 0;

    for (final entry in all.entries) {
      final uid = entry.key;
      final user = _people.of(uid);
      final isMe = uid == _me;
      if (user == null) continue;
      if (!isMe && !_people.isOnline(uid)) continue;
      if (!isMe) online++;

      // A small shift so people in one area don't sit on each other
      final hash = uid.codeUnits.fold<int>(0, (a, b) => (a * 31 + b) % 10007);
      list.add({
        'id': uid,
        'name': isMe ? 'You' : user.fullName,
        'photo': user.profilePictureUrl,
        'place': '${entry.value['area']}, ${entry.value['country']}',
        'lat': (entry.value['lat'] as num).toDouble() +
            (hash % 31 - 15) / 1000,
        'lng': (entry.value['lng'] as num).toDouble() +
            (hash ~/ 31 % 31 - 15) / 1000,
      });
    }

    _web.runJavaScript('setPeople(${jsonEncode(list)})');

    // Start facing my own area, without any animation
    if (!_centred && mine != null) {
      _centred = true;
      _web.runJavaScript('face(${mine['lat']}, ${mine['lng']})');
    }

    if (online != _online) setState(() => _online = online);
  }

  // ---------------- WHERE AM I ----------------

  Future<Map<String, dynamic>> _areaFromPhone() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw 'Turn on your phone location first';
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      throw 'Location permission is off for WAYV';
    }

    final position = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.low,
        timeLimit: Duration(seconds: 30),
      ),
    );
    return _area(position.latitude, position.longitude);
  }

  // Turns a spot into its local government or town
  Future<Map<String, dynamic>> _area(double lat, double lng) async {
    final places = await placemarkFromCoordinates(lat, lng);
    if (places.isEmpty) throw 'Could not find your area';
    final place = places.first;

    String pick(List<String?> values) => values.firstWhere(
          (v) => v != null && v.trim().isNotEmpty,
          orElse: () => '',
        )!;

    final name = pick([
      place.subAdministrativeArea,
      place.locality,
      place.administrativeArea,
    ]);
    final country = pick([place.country]);
    if (name.isEmpty) throw 'Could not find your area';

    final query = {name, place.administrativeArea ?? '', country}
        .where((v) => v.isNotEmpty)
        .join(', ');
    final found = await locationFromAddress(query);
    if (found.isEmpty) throw 'Could not find your area';

    return {
      'area': name,
      'country': country,
      // The middle of the area, rounded off
      'lat': double.parse(found.first.latitude.toStringAsFixed(2)),
      'lng': double.parse(found.first.longitude.toStringAsFixed(2)),
    };
  }

  // Take me to a country or town I searched for
  Future<void> _goTo(String value) async {
    final text = value.trim();
    if (text.isEmpty || _busy) return;
    setState(() => _busy = true);

    try {
      final found = await locationFromAddress(text);
      if (found.isEmpty) throw 'Not found';
      final spot = found.first;

      // Countries are shown from higher up than towns
      var zoom = 9.0;
      try {
        final places = await placemarkFromCoordinates(
          spot.latitude,
          spot.longitude,
        );
        final country = places.isEmpty ? null : places.first.country;
        if (country?.toLowerCase() == text.toLowerCase()) zoom = 4;
      } catch (_) {}

      await _web.runJavaScript(
        'go(${spot.latitude}, ${spot.longitude}, $zoom)',
      );
    } catch (_) {
      _say('Could not find "$text"');
    }

    if (mounted) setState(() => _busy = false);
  }

  Future<Map<String, dynamic>> _areaFromName(String text) async {
    final found = await locationFromAddress(text);
    if (found.isEmpty) throw 'Could not find that place';
    return _area(found.first.latitude, found.first.longitude);
  }

  Future<void> _save(
    String visibility,
    Future<Map<String, dynamic>> Function()? findArea,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);

    try {
      final doc = _db.collection('map').doc(_me);

      if (visibility == 'off') {
        await doc.delete();
        _mine = null;
      } else {
        final place = findArea != null
            ? await findArea()
            : _mine ?? await _areaFromPhone();
        final data = {
          'uid': _me,
          'area': place['area'],
          'country': place['country'],
          'lat': place['lat'],
          'lng': place['lng'],
          'visibility': visibility,
        };
        await doc.set({
          ...data,
          'updatedAt': FieldValue.serverTimestamp(),
        });
        _mine = data;
        if (findArea != null) {
          _web.runJavaScript('fly(${data['lat']}, ${data['lng']})');
        }
        _say('You show at ${data['area']}, ${data['country']}');
      }
      _push();
    } catch (e) {
      _say('$e');
    }

    if (mounted) setState(() => _busy = false);
  }

  void _settings() {
    final current = _mine?['visibility'] as String? ?? 'off';
    final typed = TextEditingController();

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (sheet) {
        Widget choice(String value, String title, String hint) => ListTile(
              leading: Icon(
                current == value
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: Colors.black,
              ),
              title: Text(title),
              subtitle: Text(hint),
              onTap: () {
                Navigator.pop(sheet);
                _save(value, null);
              },
            );

        return SafeArea(
          child: Padding(
            padding: EdgeInsets.only(
              bottom: MediaQuery.of(sheet).viewInsets.bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Padding(
                    padding: EdgeInsets.all(14),
                    child: Text(
                      'Who can see me on the map?',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  choice('friends', 'Friends only',
                      'You follow each other'),
                  choice('everyone', 'Everyone', 'Anyone on WAYV'),
                  choice('off', 'Nobody', 'Remove me from the map'),
                  const Divider(),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16),
                    child: Text(
                      'Only your area is saved, never your exact spot.',
                      style: TextStyle(color: Colors.black54),
                    ),
                  ),
                  ListTile(
                    leading: const Icon(Icons.my_location),
                    title: const Text('Update my area from my phone'),
                    onTap: () {
                      Navigator.pop(sheet);
                      _save(
                        current == 'off' ? 'friends' : current,
                        _areaFromPhone,
                      );
                    },
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: TextField(
                      controller: typed,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        labelText: 'Wrong area? Type your town',
                        hintText: 'Bwari, Nigeria',
                      ),
                      onSubmitted: (value) {
                        final text = value.trim();
                        if (text.isEmpty) return;
                        Navigator.pop(sheet);
                        _save(
                          current == 'off' ? 'friends' : current,
                          () => _areaFromName(text),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  void _openPerson(String uid) {
    if (uid == _me) {
      _settings();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => UserProfileScreen(uid: uid)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mine = _mine;

    return Scaffold(
      backgroundColor: const Color(0xFF060A1C),
      appBar: AppBar(
        backgroundColor: const Color(0xFF060A1C),
        foregroundColor: Colors.white,
        elevation: 0,
        title: _searching
            ? TextField(
                controller: _query,
                autofocus: true,
                textInputAction: TextInputAction.search,
                style: const TextStyle(color: Colors.white),
                cursorColor: Colors.white,
                decoration: const InputDecoration(
                  hintText: 'Search a country or town',
                  hintStyle: TextStyle(color: Colors.white54),
                  border: InputBorder.none,
                ),
                onSubmitted: _goTo,
              )
            : Text('World  •  $_online online'),
        actions: [
          IconButton(
            // The X clears the words first, then closes search
            onPressed: () => setState(() {
              if (!_searching) {
                _searching = true;
              } else if (_query.text.isNotEmpty) {
                _query.clear();
              } else {
                _searching = false;
              }
            }),
            icon: Icon(_searching ? Icons.close : Icons.search),
          ),
          IconButton(
            onPressed: _settings,
            icon: const Icon(Icons.tune),
          ),
        ],
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _web),
          if (_busy)
            const Center(
              child: CircularProgressIndicator(color: Colors.white),
            ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 36,
            child: SafeArea(
              child: Center(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.black,
                  ),
                  onPressed: _busy
                      ? null
                      : () {
                          if (mine == null) {
                            _settings();
                          } else {
                            _web.runJavaScript(
                              'fly(${mine['lat']}, ${mine['lng']})',
                            );
                          }
                        },
                  icon: const Icon(Icons.my_location),
                  label: Text(mine == null ? 'Put me on the map' : 'Find me'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------- THE GLOBE AND THE NIGHT SKY ----------------

const _mapPage = r'''
<!doctype html>
<html>
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,user-scalable=no">
<link rel="stylesheet" href="https://unpkg.com/maplibre-gl@5.6.0/dist/maplibre-gl.css">
<script src="https://unpkg.com/maplibre-gl@5.6.0/dist/maplibre-gl.js"></script>
<style>
  html,body{margin:0;height:100%;overflow:hidden;font-family:sans-serif;
    background:linear-gradient(#04061a,#0c1232 55%,#18183f)}
  #sky,#map{position:absolute;left:0;top:0;width:100%;height:100%}
  .person{position:relative;width:38px;height:38px}
  .person img,.person .blank{width:34px;height:34px;border-radius:50%;
    border:2px solid #fff;object-fit:cover;background:#778}
  .dot{position:absolute;right:0;bottom:0;width:11px;height:11px;
    border-radius:50%;background:#28dc64;border:2px solid #fff}
  .label{position:absolute;top:40px;left:50%;transform:translateX(-50%);
    white-space:nowrap;text-align:center;color:#fff;font-size:11px;
    text-shadow:0 0 3px #000,0 0 3px #000}
  #offline{position:absolute;top:45%;width:100%;text-align:center;color:#fff}
</style>
</head>
<body>
<canvas id="sky"></canvas>
<div id="map"></div>
<script>
// Night sky: twinkling stars and shooting stars
var sky = document.getElementById('sky'), ctx = sky.getContext('2d');
var stars = [], shots = [], w, h, last = 0, next = 800;
function size() {
  var r = window.devicePixelRatio || 1;
  w = innerWidth; h = innerHeight;
  sky.width = w * r; sky.height = h * r;
  ctx.setTransform(r, 0, 0, r, 0, 0);
  stars = [];
  for (var i = 0; i < 180; i++) {
    stars.push({x: Math.random() * w, y: Math.random() * h,
      r: Math.random() < .08 ? 1.7 : .4 + Math.random() * .8,
      p: Math.random() * 6.3, s: .6 + Math.random() * 1.8});
  }
}
function cloud(x, y, r, color) {
  var g = ctx.createRadialGradient(x, y, 0, x, y, r);
  g.addColorStop(0, color); g.addColorStop(1, 'rgba(0,0,0,0)');
  ctx.fillStyle = g; ctx.fillRect(x - r, y - r, r * 2, r * 2);
}
function draw(t) {
  requestAnimationFrame(draw);
  if (t - last < 33) return;
  var dt = Math.min(t - last, 100) / 1000; last = t;
  ctx.clearRect(0, 0, w, h);
  cloud(w * .2, h * .22, w * .7, 'rgba(70,20,110,.35)');
  cloud(w * .85, h * .75, w * .8, 'rgba(20,60,130,.35)');
  stars.forEach(function (s) {
    ctx.globalAlpha = .55 + .45 * Math.sin(t / 1000 * s.s + s.p);
    ctx.fillStyle = '#fffaeb';
    ctx.beginPath(); ctx.arc(s.x, s.y, s.r, 0, 6.3); ctx.fill();
  });
  ctx.globalAlpha = 1;
  if (t > next) {
    var d = Math.random() < .5 ? 1 : -1;
    shots.push({x: d > 0 ? Math.random() * w * .5 : w * (.5 + Math.random() * .5),
      y: Math.random() * h * .5, d: d, life: 0});
    next = t + 900 + Math.random() * 2200;
  }
  shots = shots.filter(function (s) { return s.life < 1; });
  shots.forEach(function (s) {
    s.life += dt / 1.1; s.x += s.d * 260 * dt; s.y += 145 * dt;
    var a = Math.max(0, Math.sin(Math.PI * Math.min(s.life, 1)));
    var tx = s.x - s.d * 110, ty = s.y - 61;
    var g = ctx.createLinearGradient(s.x, s.y, tx, ty);
    g.addColorStop(0, 'rgba(255,255,255,' + a + ')');
    g.addColorStop(1, 'rgba(160,190,255,0)');
    ctx.strokeStyle = g; ctx.lineWidth = 2;
    ctx.beginPath(); ctx.moveTo(s.x, s.y); ctx.lineTo(tx, ty); ctx.stroke();
  });
}
addEventListener('resize', size);
size(); requestAnimationFrame(draw);

// The globe. It only moves when you move it.
var map = null, markers = {};
if (window.maplibregl) {
  map = new maplibregl.Map({
    container: 'map',
    style: 'https://tiles.openfreemap.org/styles/liberty',
    center: [10, 15],
    zoom: 1.3,
    minZoom: .8,
    maxZoom: 11,
    dragRotate: false,
    pitchWithRotate: false,
    touchPitch: false,
    attributionControl: {compact: true}
  });
  map.touchZoomRotate.disableRotation();
  map.on('style.load', function () { map.setProjection({type: 'globe'}); });
} else {
  var note = document.createElement('div');
  note.id = 'offline';
  note.textContent = 'No internet. Open the map again later.';
  document.body.appendChild(note);
}

function setPeople(list) {
  if (!map) return;
  var seen = {};
  list.forEach(function (p) {
    seen[p.id] = true;
    var key = p.name + p.photo + p.place;
    var old = markers[p.id];
    if (old && old.key === key) { old.marker.setLngLat([p.lng, p.lat]); return; }
    if (old) old.marker.remove();
    var el = document.createElement('div');
    el.className = 'person';
    var face = document.createElement(p.photo ? 'img' : 'div');
    if (p.photo) face.src = p.photo; else face.className = 'blank';
    var dot = document.createElement('div');
    dot.className = 'dot';
    var label = document.createElement('div');
    label.className = 'label';
    var name = document.createElement('b');
    name.textContent = p.name;
    var place = document.createElement('div');
    place.textContent = p.place;
    label.appendChild(name);
    label.appendChild(place);
    el.appendChild(face);
    el.appendChild(dot);
    el.appendChild(label);
    el.addEventListener('click', function () { Wayv.postMessage(p.id); });
    var marker = new maplibregl.Marker({element: el})
      .setLngLat([p.lng, p.lat]).addTo(map);
    markers[p.id] = {marker: marker, key: key};
  });
  Object.keys(markers).forEach(function (id) {
    if (!seen[id]) { markers[id].marker.remove(); delete markers[id]; }
  });
}
function go(lat, lng, zoom) { if (map) map.flyTo({center: [lng, lat], zoom: zoom}); }
function face(lat, lng) { if (map) map.jumpTo({center: [lng, lat], zoom: 2.2}); }
function fly(lat, lng) { if (map) map.flyTo({center: [lng, lat], zoom: 9}); }

Wayv.postMessage('ready');
</script>
</body>
</html>
''';
