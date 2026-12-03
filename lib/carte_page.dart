import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class CartePage extends StatefulWidget {
  const CartePage({super.key});

  @override
  State<CartePage> createState() => _CartePageState();
}

class _CartePageState extends State<CartePage> {
  final MapController _mapController = MapController();

  static const List<String> _filtresCategories = [
    'toutes',
    'voirie',
    'eclairage',
    'dechets',
    'eau',
    'espaces_verts',
    'signalisation',
    'autre',
    'hors_sujet',
  ];

  static const LatLng _centreParDefaut = LatLng(34.4250, 8.7842);

  String _categorieSelectionnee = 'toutes';
  bool _centreApplique = false;

  Color _couleurSelonEtat(String etat) {
    switch (etat.toLowerCase()) {
      case 'resolu':
      case 'résolu':
        return Colors.green;
      case 'pris en charge':
      case 'pris_en_charge':
      case 'en_cours':
      case 'en cours':
        return Colors.orange;
      case 'nouveau':
      default:
        return Colors.red;
    }
  }

  String _libelleEtat(String etat) {
    switch (etat.toLowerCase()) {
      case 'resolu':
      case 'résolu':
        return 'Résolu';
      case 'pris en charge':
      case 'pris_en_charge':
      case 'en_cours':
      case 'en cours':
        return 'Pris en charge';
      case 'nouveau':
      default:
        return 'Nouveau';
    }
  }

  void _afficherDetailsSignalement(Map<String, dynamic> data) {
    final String categorie = (data['categorie'] ?? 'autre').toString();
    final String etat = (data['etat'] ?? 'nouveau').toString();
    final String gravite = (data['gravite'] ?? 1).toString();
    final String description = (data['description'] ?? '').toString();
    final String? photoUrl = data['photoUrl'] as String?;
    final double? lat = (data['lat'] as num?)?.toDouble();
    final double? lng = (data['lng'] as num?)?.toDouble();

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Catégorie : $categorie',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Chip(
                      backgroundColor: _couleurSelonEtat(etat).withOpacity(0.15),
                      label: Text(
                        _libelleEtat(etat),
                        style: TextStyle(
                          color: _couleurSelonEtat(etat),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Gravité : $gravite / 3'),
                if (lat != null && lng != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Position : ${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
                    style: const TextStyle(color: Colors.grey),
                  ),
                ],
                const SizedBox(height: 12),
                const Text(
                  'Description',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  description.isEmpty ? 'Aucune description.' : description,
                ),
                if (photoUrl != null && photoUrl.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      photoUrl,
                      height: 160,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) =>
                      const Text('Image non disponible'),
                    ),
                  ),
                ],
                const SizedBox(height: 14),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Carte des signalements'),
        backgroundColor: Colors.pink[100],
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            color: Colors.pink.shade50,
            child: Row(
              children: [
                const Icon(Icons.filter_list, color: Colors.pink),
                const SizedBox(width: 8),
                const Text(
                  'Catégorie :',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField(
                    value: _categorieSelectionnee,
                    isDense: true,
                    decoration: const InputDecoration(
                      contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      border: OutlineInputBorder(),
                      filled: true,
                      fillColor: Colors.white,
                    ),
                    items: _filtresCategories
                        .map(
                          (cat) => DropdownMenuItem(
                        value: cat,
                        child: Text(
                          cat == 'toutes' ? 'Toutes les catégories' : cat,
                        ),
                      ),
                    )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        setState(() {
                          _categorieSelectionnee = value.toString();
                        });
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _LegendeItem(couleur: Colors.red, libelle: 'Nouveau'),
                _LegendeItem(couleur: Colors.orange, libelle: 'Pris en charge'),
                _LegendeItem(couleur: Colors.green, libelle: 'Résolu'),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder(
              stream: FirebaseFirestore.instance
                  .collection('signalements')
                  .snapshots(),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (snapshot.hasError) {
                  return Center(
                    child: Text('Erreur carte : ${snapshot.error}'),
                  );
                }

                final docs = snapshot.data?.docs ?? [];
                final List<Marker> markers = [];
                LatLng? premierPoint;

                for (final doc in docs) {
                  final raw = doc.data();
                  final Map<String, dynamic> data =
                  raw is Map<String, dynamic> ? raw : <String, dynamic>{};

                  final String categorie =
                  (data['categorie'] ?? 'autre').toString();

                  if (_categorieSelectionnee != 'toutes' &&
                      categorie != _categorieSelectionnee) {
                    continue;
                  }

                  final double? lat = (data['lat'] as num?)?.toDouble();
                  final double? lng = (data['lng'] as num?)?.toDouble();
                  if (lat == null || lng == null) continue;

                  final point = LatLng(lat, lng);
                  premierPoint ??= point;

                  final String etat = (data['etat'] ?? 'nouveau').toString();
                  final Color couleur = _couleurSelonEtat(etat);

                  markers.add(
                    Marker(
                      point: point,
                      width: 44,
                      height: 44,
                      child: GestureDetector(
                        onTap: () => _afficherDetailsSignalement(data),
                        child: Icon(
                          Icons.location_pin,
                          size: 42,
                          color: couleur,
                        ),
                      ),
                    ),
                  );
                }

                if (!_centreApplique && premierPoint != null) {
                  _centreApplique = true;
                  final target = premierPoint;
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) {
                      _mapController.move(target, 13);
                    }
                  });
                }

                return Stack(
                  children: [
                    FlutterMap(
                      mapController: _mapController,
                      options: const MapOptions(
                        initialCenter: _centreParDefaut,
                        initialZoom: 13,
                      ),
                      children: [
                        TileLayer(
                          urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                          userAgentPackageName:
                          'com.example.signalement_urbain',
                        ),
                        MarkerLayer(markers: markers),
                      ],
                    ),
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.85),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          '© OpenStreetMap',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendeItem extends StatelessWidget {
  final Color couleur;
  final String libelle;

  const _LegendeItem({
    required this.couleur,
    required this.libelle,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.circle, size: 12, color: couleur),
        const SizedBox(width: 4),
        Text(libelle, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}