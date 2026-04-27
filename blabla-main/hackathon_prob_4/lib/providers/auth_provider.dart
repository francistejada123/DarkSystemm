import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user.dart';

class AuthProvider extends ChangeNotifier {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  AppUser? _currentUser;
  bool _isLoading = false;

  AppUser? get currentUser => _currentUser;
  bool get isLoading => _isLoading;
  bool get isLoggedIn => _currentUser != null;

  AuthProvider() {
    _auth.authStateChanges().listen(_onAuthStateChanged);
  }

  Future<void> _onAuthStateChanged(User? user) async {
    if (user != null) {
      _isLoading = true;
      notifyListeners();

      final doc = await _firestore.collection('users').doc(user.uid).get();
      if (doc.exists) {
        _currentUser = AppUser.fromMap(user.uid, doc.data()!);
      } else {
        _currentUser = AppUser(
          id: user.uid,
          email: user.email ?? '',
          name: '',
          role: 'student',
          department: '',
        );
      }

      _isLoading = false;
      notifyListeners();
    } else {
      _currentUser = null;
      notifyListeners();
    }
  }

  Future<AppUser?> signIn(String email, String password) async {
    _isLoading = true;
    notifyListeners();

    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final appUser = await _loadUserFromDoc(result.user!.uid);
      _currentUser = appUser;
      _isLoading = false;
      notifyListeners();
      return appUser;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<AppUser?> signUp(
    String email,
    String password,
    String name,
    String role,
    String department,
  ) async {
    _isLoading = true;
    notifyListeners();

    try {
      final result = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      final user = AppUser(
        id: result.user!.uid,
        email: email,
        name: name,
        role: role,
        department: department,
        studentId: '',
        program: '',
      );

      await _firestore
          .collection('users')
          .doc(result.user!.uid)
          .set(user.toMap());

      _currentUser = user;
      _isLoading = false;
      notifyListeners();
      return user;
    } catch (e) {
      _isLoading = false;
      notifyListeners();
      rethrow;
    }
  }

  Future<AppUser?> _loadUserFromDoc(String uid) async {
    final doc = await _firestore.collection('users').doc(uid).get();
    if (doc.exists) {
      return AppUser.fromMap(uid, doc.data()!);
    }
    return null;
  }

  Future<void> signOut() async {
    await _auth.signOut();
    _currentUser = null;
    notifyListeners();
  }
}
