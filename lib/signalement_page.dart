import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:geolocator/geolocator.dart';
import 'package:firebase_ai/firebase_ai.dart';

class SignalementPage extends StatefulWidget {
  const SignalementPage({super.key});

  @override
  State<SignalementPage> createState() => _SignalementPageState();
}

class _SignalementPageState extends State<SignalementPage> {
  final ImagePicker _picker = ImagePicker();
  final TextEditingController _descriptionController = TextEditingController();

  static const List<String> _categories = [
    'voirie',
    'eclairage',
    'dechets',
    'eau',
    'espaces_verts',
    'signalisation',
    'autre',
    'hors_sujet',
  ];

  File? _imageFile;
  double? _lat;
  double? _lng;
  String _categorie = 'voirie';
  int _gravite = 2;

  bool _isGettingLocation = false;
  bool _isAnalyzingAi = false;
  bool _isSubmitting = false;
  String? _aiMessage;

  @override
  void initState() {
    super.initState();
    _recupererPosition();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<File> _compresserImage(File file) async {
    final outPath =
        '${file.parent.path}/comp_${DateTime.now().millisecondsSinceEpoch}.jpg';
    final XFile? compressed = await FlutterImageCompress.compressAndGetFile(
      file.absolute.path,
      outPath,
      minWidth: 768,
      minHeight: 768,
      quality: 75,
    );
    return compressed != null ? File(compressed.path) : file;
  }

  Future<void> _choisirImage(ImageSource source) async {
    try {
      final XFile? picked = await _picker.pickImage(source: source);
      if (picked == null) return;

      final compressed = await _compresserImage(File(picked.path));
      if (!mounted) return;
      setState(() {
        _imageFile = compressed;
        _aiMessage = null;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Erreur lors de la sélection de l'image.")),
      );
    }
  }

  Future<void> _recupererPosition() async {
    setState(() => _isGettingLocation = true);
    try {
      final bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Activez le GPS pour obtenir la position.")),
        );
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Permission de localisation refusée.")),
        );
        return;
      }

      final Position pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
      });
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Impossible de récupérer la position GPS.")),
      );
    } finally {
      if (mounted) {
        setState(() => _isGettingLocation = false);
      }
    }
  }

  Future<void> _analyserAvecIa() async {
    if (_imageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Ajoutez d'abord une photo.")),
      );
      return;
    }

    setState(() {
      _isAnalyzingAi = true;
      _aiMessage = null;
    });

    try {
      final bytes = await _imageFile!.readAsBytes();
      final model = FirebaseAI.googleAI().generativeModel(
        model: 'gemini-2.5-flash',
      );

      const prompt = '''
Analyse cette image de signalement urbain et réponds UNIQUEMENT par un objet JSON valide (sans markdown) avec exactement ces clés :
{
  "categorie": "voirie|eclairage|dechets|eau|espaces_verts|signalisation|autre|hors_sujet",
  "gravite": 1,
  "description": "courte description en français <= 200 caractères",
  "personne_identifiable": false
}
Règles :
- gravite : entier 1 (faible), 2 (moyen) ou 3 (urgent/dangereux).
- personne_identifiable : true si un visage ou une personne est clairement reconnaissable.
- hors_sujet : si ce n'est pas un problème urbain/voirie/espace public.
''';

      final response = await model.generateContent([
        Content.multi([
          InlineDataPart('image/jpeg', bytes),
          TextPart(prompt),
        ]),
      ]);

      String rawText = (response.text ?? '').trim();
      rawText = rawText
          .replaceAll(RegExp(r'^```json\s*', caseSensitive: false), '')
          .replaceAll(RegExp(r'^```\s*', caseSensitive: false), '')
          .replaceAll(RegExp(r'\s*```$'), '')
          .trim();

      final Map<String, dynamic> jsonMap =
      jsonDecode(rawText) as Map<String, dynamic>;

      final String cat = (jsonMap['categorie'] as String?) ?? 'autre';
      final int grav = (jsonMap['gravite'] is int)
          ? (jsonMap['gravite'] as int).clamp(1, 3)
          : 2;
      String desc = (jsonMap['description'] as String?) ?? '';
      if (desc.length > 200) {
        desc = desc.substring(0, 200);
      }
      final bool personneIdentifiable =
          (jsonMap['personne_identifiable'] as bool?) ?? false;

      if (!mounted) return;
      setState(() {
        if (_categories.contains(cat)) {
          _categorie = cat;
        }
        _gravite = grav;
        if (desc.isNotEmpty) {
          _descriptionController.text = desc;
        }

        if (personneIdentifiable) {
          _aiMessage =
          "Attention : une personne semble identifiable sur la photo. Reprenez la photo pour protéger la vie privée.";
        } else if (_categorie == 'hors_sujet') {
          _aiMessage =
          "Image détectée comme hors sujet : choisissez manuellement la catégorie appropriée.";
        } else {
          _aiMessage = "Analyse IA terminée. Vérifiez les champs avant envoi.";
        }
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _aiMessage =
        "Analyse IA indisponible pour le moment : vous pouvez remplir le formulaire manuellement.";
      });
    } finally {
      if (mounted) {
        setState(() => _isAnalyzingAi = false);
      }
    }
  }

  Future<void> _envoyerSignalement() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Vous devez être connecté.")),
      );
      return;
    }

    final description = _descriptionController.text.trim();
    if (_imageFile == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("La photo est obligatoire.")),
      );
      return;
    }
    if (_lat == null || _lng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("La position GPS est obligatoire.")),
      );
      return;
    }
    if (description.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Ajoutez une description.")),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      final String fileName =
          'signalements/${user.uid}_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final Reference ref = FirebaseStorage.instance.ref().child(fileName);
      await ref.putFile(_imageFile!);
      final String photoUrl = await ref.getDownloadURL();

      await FirebaseFirestore.instance.collection('signalements').add({
        'auteur': user.uid,
        'photoUrl': photoUrl,
        'categorie': _categorie,
        'gravite': _gravite,
        'description': description,
        'lat': _lat,
        'lng': _lng,
        'etat': 'nouveau',
        'nbSoutiens': 0,
        'creeLe': FieldValue.serverTimestamp(),
        'majLe': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Signalement envoyé avec succès !")),
      );
      Navigator.pop(context);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Erreur lors de l'envoi du signalement.")),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Nouveau signalement'),
        backgroundColor: Colors.pink[100],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_imageFile != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.file(
                  _imageFile!,
                  height: 200,
                  fit: BoxFit.cover,
                ),
              )
            else
              Container(
                height: 160,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text('Aucune photo sélectionnée'),
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _choisirImage(ImageSource.camera),
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Caméra'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => _choisirImage(ImageSource.gallery),
                    icon: const Icon(Icons.photo_library),
                    label: const Text('Galerie'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: _isAnalyzingAi ? null : _analyserAvecIa,
              icon: const Icon(Icons.auto_awesome),
              label: _isAnalyzingAi
                  ? const Text('Analyse IA en cours...')
                  : const Text('Analyser avec l’IA'),
            ),
            if (_aiMessage != null) ...[
              const SizedBox(height: 8),
              Text(
                _aiMessage!,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
            ],
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              value: _categorie,
              decoration: const InputDecoration(
                labelText: 'Catégorie',
                border: OutlineInputBorder(),
              ),
              items: _categories
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (val) {
                if (val != null) setState(() => _categorie = val);
              },
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<int>(
              value: _gravite,
              decoration: const InputDecoration(
                labelText: 'Gravité (1 = faible, 3 = urgent)',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 1, child: Text('1 - Faible')),
                DropdownMenuItem(value: 2, child: Text('2 - Moyen')),
                DropdownMenuItem(value: 3, child: Text('3 - Urgent')),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _gravite = val);
              },
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _descriptionController,
              maxLength: 200,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _isGettingLocation
                        ? 'Récupération GPS...'
                        : (_lat != null && _lng != null)
                        ? 'GPS : ${_lat!.toStringAsFixed(5)}, ${_lng!.toStringAsFixed(5)}'
                        : 'GPS non disponible',
                  ),
                ),
                TextButton.icon(
                  onPressed: _isGettingLocation ? null : _recupererPosition,
                  icon: const Icon(Icons.my_location),
                  label: const Text('Actualiser GPS'),
                ),
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: _isSubmitting ? null : _envoyerSignalement,
                child: _isSubmitting
                    ? const CircularProgressIndicator()
                    : const Text('Envoyer le signalement'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}