import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../core/env.dart';

FirebaseAuth get auth => FirebaseAuth.instance;
FirebaseFirestore get firestore => FirebaseFirestore.instance;
FirebaseStorage get storage => FirebaseStorage.instance;
FirebaseFunctions get functions => FirebaseFunctions.instanceFor(region: functionsRegion);
