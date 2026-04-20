import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'login.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class AdminPage extends StatefulWidget {
  const AdminPage({super.key});

  @override
  State<AdminPage> createState() => _AdminPageState();
}

class _AdminPageState extends State<AdminPage> {
  int currentIndex = 0;
  final User? user = FirebaseAuth.instance.currentUser;

  late final Stream<QuerySnapshot> patientsStream;
  late final Stream<QuerySnapshot> doctorsStream;
  late final Stream<QuerySnapshot> paymentsStream;

  @override
  void initState() {
    super.initState();

    patientsStream = FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'patient')
        .snapshots();

    doctorsStream = FirebaseFirestore.instance
        .collection('users')
        .where('role', isEqualTo: 'doctor')
        .snapshots();

    paymentsStream = user != null
        ? FirebaseFirestore.instance
            .collection('notifications')
            .where('adminVisible', isEqualTo: true)
            .where('type', whereIn: ['cash', 'online'])
            .orderBy('createdAt', descending: true)
            .snapshots()
        : const Stream.empty();
  }

  Future<void> deleteUser(String authUid) async {
    final user = FirebaseAuth.instance.currentUser;
    final token = await user?.getIdToken();

    final response = await http.post(
      Uri.parse("http://192.168.1.77:3000/deleteUser"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode({"uid": authUid}),
    );

    if (response.statusCode == 200) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("User deleted successfully")),
      );
    } else {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: ${response.body}")),
      );
    }
  }

  Widget patientsPage() {
    return Container(
      color: Colors.white,
      child: StreamBuilder<QuerySnapshot>(
        stream: patientsStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];
          final visibleDocs = docs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return data['deleted'] == null || data['deleted'] == false;
          }).toList();

          if (visibleDocs.isEmpty) {
            return const Center(child: Text("No patients found"));
          }

          return ListView.builder(
            itemCount: visibleDocs.length,
            itemBuilder: (context, index) {
              final data = visibleDocs[index].data() as Map<String, dynamic>;
              final docId = visibleDocs[index].id;
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                color: Colors.grey.shade50,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.blue.shade100,
                    child: const Icon(Icons.person, color: Colors.black),
                  ),
                  title: Text(data['name'] ?? 'Unknown'),
                  subtitle: Text("Email: ${data['email'] ?? 'N/A'}"),
                  trailing: IconButton(
                    icon: const FaIcon(
                      FontAwesomeIcons.trashCan,
                      color: Colors.red,
                    ),
                    onPressed: () => deleteUser(docId),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget doctorsPage() {
    return Container(
      color: Colors.white,
      child: StreamBuilder<QuerySnapshot>(
        stream: doctorsStream,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text("Error: ${snapshot.error}"));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snapshot.data?.docs ?? [];
          final visibleDocs = docs.where((doc) {
            final data = doc.data() as Map<String, dynamic>;
            return data['deleted'] == null || data['deleted'] == false;
          }).toList();

          if (visibleDocs.isEmpty) {
            return const Center(child: Text("No doctors found"));
          }

          return ListView.builder(
            itemCount: visibleDocs.length,
            itemBuilder: (context, index) {
              final data = visibleDocs[index].data() as Map<String, dynamic>;
              final docId = visibleDocs[index].id;
              return Card(
                margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                color: Colors.grey.shade50,
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: Colors.blue.shade100,
                    child: const FaIcon(
                      FontAwesomeIcons.userDoctor,
                      color: Colors.black,
                    ),
                  ),
                  title: Text(data['name'] ?? 'Dr. Unknown'),
                  subtitle: Text(
                    "Specialty: ${data['specialty'] ?? 'General'}",
                  ),
                  trailing: IconButton(
                    icon: const FaIcon(
                      FontAwesomeIcons.trashCan,
                      color: Colors.red,
                    ),
                    onPressed: () => deleteUser(docId),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget paymentsPage() {
    if (user == null) {
      return const Center(child: Text("User not logged in"));
    }

    return StreamBuilder<QuerySnapshot>(
      stream: paymentsStream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(child: Text("Error: ${snapshot.error}"));
        }

        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final docs = snapshot.data!.docs;
        if (docs.isEmpty) {
          return const Center(child: Text("No payment notifications"));
        }

        return ListView.builder(
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final senderId = data['senderId'] ?? '';
            // try common keys for doctor id (adjust if your schema uses a different key)
            final doctorIdCandidates = <String>[
              if (data['doctorId'] != null) data['doctorId'].toString(),
              if (data['receiverId'] != null) data['receiverId'].toString(),
              if (data['to'] != null) data['to'].toString(),
            ];
            final doctorId = doctorIdCandidates.isNotEmpty
                ? doctorIdCandidates.firstWhere((s) => s.isNotEmpty, orElse: () => '')
                : '';

            // build futures list conditionally (no invalid dummy DocumentSnapshot)
            final futures = <Future<DocumentSnapshot>>[
              FirebaseFirestore.instance.collection('users').doc(senderId).get(),
            ];
            if (doctorId.isNotEmpty) {
              futures.add(FirebaseFirestore.instance.collection('users').doc(doctorId).get());
            }

            return Card(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              color: Colors.grey.shade50,
              child: FutureBuilder<List<DocumentSnapshot>>(
                future: Future.wait(futures),
                builder: (context, bothSnapshot) {
                  String senderName = "Loading...";
                  String doctorName = doctorId.isNotEmpty ? "Loading..." : "Not specified";

                  if (bothSnapshot.connectionState == ConnectionState.done) {
                    if (bothSnapshot.hasData && bothSnapshot.data!.isNotEmpty) {
                      final senderDoc = bothSnapshot.data!.length > 0 ? bothSnapshot.data![0] : null;
                      final doctorDoc = bothSnapshot.data!.length > 1 ? bothSnapshot.data![1] : null;

                      if (senderDoc != null && senderDoc.exists) {
                        final senderData = senderDoc.data() as Map<String, dynamic>?;
                        senderName = senderData?['name'] ?? 'Unknown User';
                      } else {
                        senderName = "Deleted/Unknown User";
                      }

                      if (doctorDoc != null && doctorDoc.exists) {
                        final doctorData = doctorDoc.data() as Map<String, dynamic>?;
                        doctorName = doctorData?['name'] ?? 'Unknown Doctor';
                      } else {
                        doctorName = doctorId.isNotEmpty ? "Unknown Doctor" : "Not specified";
                      }
                    } else {
                      senderName = "Deleted/Unknown User";
                      doctorName = doctorId.isNotEmpty ? "Unknown Doctor" : "Not specified";
                    }
                  }

                  return ListTile(
                    leading: const CircleAvatar(
                      backgroundColor: Colors.green,
                      child: Icon(Icons.attach_money, color: Colors.white),
                    ),
                    title: Text(data['message'] ?? "Payment Notification"),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("From: $senderName"),
                        Text("To: $doctorName"),
                      ],
                    ),
                    trailing: Text(
                      data['type']?.toString().toUpperCase() ?? "CASH",
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.green,
                      ),
                    ),
                  );
                },
              ),
            );
          },
        );
      },
    );
  }

  Widget profilePage() {
    return Container(
      color: Colors.white,
      child: Center(
        child: Container(
          padding: const EdgeInsets.all(20),
          margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 40),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: Colors.grey.withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const FaIcon(
                FontAwesomeIcons.userGear,
                size: 80,
                color: Colors.blue,
              ),
              const SizedBox(height: 10),
              Text(
                user?.email ?? "Admin Account",
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                "Administrator Access",
                style: TextStyle(fontSize: 16, color: Colors.grey),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                  if (!mounted) return;
                  Navigator.pushAndRemoveUntil(
                    context,
                    MaterialPageRoute(builder: (_) => const LoginPage()),
                    (route) => false,
                  );
                },
                icon: const Icon(Icons.logout, color: Colors.red),
                label: const Text(
                  "Logout",
                  style: TextStyle(color: Colors.red),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Colors.red),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 12,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget getBody() {
    switch (currentIndex) {
      case 0:
        return patientsPage();
      case 1:
        return doctorsPage();
      case 2:
        return paymentsPage();
      case 3:
        return profilePage();
      default:
        return patientsPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          "DocTime",
          style: TextStyle(
            color: Colors.blue,
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
      ),
      body: getBody(),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Colors.grey, width: 0.5)),
        ),
        child: BottomNavigationBar(
          currentIndex: currentIndex,
          type: BottomNavigationBarType.fixed,
          selectedItemColor: Colors.blue,
          unselectedItemColor: Colors.black,
          backgroundColor: Colors.white,
          elevation: 0,
          selectedLabelStyle: const TextStyle(fontSize: 13),
          unselectedLabelStyle: const TextStyle(fontSize: 13),
          onTap: (index) => setState(() => currentIndex = index),
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.people, size: 18),
              label: "Patients",
            ),
            BottomNavigationBarItem(
              icon: FaIcon(FontAwesomeIcons.stethoscope, size: 18),
              label: "Doctors",
            ),
            BottomNavigationBarItem(
              icon: Icon(Icons.payment, size: 18),
              label: "Payments",
            ),
            BottomNavigationBarItem(
              icon: FaIcon(FontAwesomeIcons.user, size: 18),
              label: "Profile",
            ),
          ],
        ),
      ),
    );
  }
}
