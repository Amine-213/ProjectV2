import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class NotificationPage extends StatelessWidget {
  const NotificationPage({super.key});

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      return Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: const Text("Notifications"),
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
          elevation: 0,
          scrolledUnderElevation: 0,
          surfaceTintColor: Colors.transparent,
        ),
        body: const Center(child: Text("User not logged in")),
      );
    }

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text("Notifications"),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('notifications')
            .where('receiverId', isEqualTo: user.uid)
            .orderBy('createdAt', descending: true)
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text("Error loading notifications"));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];

          if (docs.isEmpty) {
            return const Center(child: Text("No notifications"));
          }

          return ListView.separated(
            itemCount: docs.length,
            separatorBuilder: (_, __) =>
                const Divider(height: 1, color: Color(0xFFEAEAEA)),
            itemBuilder: (context, index) {
              final data = docs[index].data() as Map<String, dynamic>;
              final message = data['message']?.toString() ?? "Notification";
              final type = data['type']?.toString() ?? "";
              final timestamp = data['createdAt'];

              String timeText = "";
              if (timestamp is Timestamp) {
                final dt = timestamp.toDate();
                timeText =
                    "${dt.day.toString().padLeft(2, '0')}/"
                    "${dt.month.toString().padLeft(2, '0')}/"
                    "${dt.year}  "
                    "${dt.hour.toString().padLeft(2, '0')}:"
                    "${dt.minute.toString().padLeft(2, '0')}";
              }

              IconData icon = Icons.notifications;

              if (type == 'reminder') icon = Icons.alarm_on;

              if (type == 'appointment') icon = Icons.calendar_today;
              if (type == 'cash' || type == 'online') icon = Icons.payment;

              return ListTile(
                tileColor: Colors.white,
                leading: CircleAvatar(
                  backgroundColor: Colors.blue.withOpacity(0.12),
                  child: Icon(icon, color: Colors.blue),
                ),
                title: Text(
                  message,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: timeText.isEmpty ? null : Text(timeText),
              );
            },
          );
        },
      ),
    );
  }
}
