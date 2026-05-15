import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../../models/sos_request.dart';
import '../../services/rescue_service.dart';
import 'send_sos_screen.dart';
import 'rescue_tracking_screen.dart';

class SendOrOpenSosScreen extends StatefulWidget {
  const SendOrOpenSosScreen({super.key});

  @override
  State<SendOrOpenSosScreen> createState() => _SendOrOpenSosScreenState();
}

class _SendOrOpenSosScreenState extends State<SendOrOpenSosScreen> {
  final RescueService _rescueService = RescueService();

  @override
  void initState() {
    super.initState();
    _checkActiveSos();
  }

  Future<void> _checkActiveSos() async {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('User not logged in')),
      );

      Navigator.pop(context);
      return;
    }

    try {
      final SosRequest? activeSos =
          await _rescueService.getUserActiveSos(user.uid);

      if (!mounted) return;

      if (activeSos != null) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => RescueTrackingScreen(sosId: activeSos.id),
          ),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => const SendSosScreen(),
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to check active SOS: $e')),
      );

      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade100,
      body: const Center(
        child: CircularProgressIndicator(),
      ),
    );
  }
}