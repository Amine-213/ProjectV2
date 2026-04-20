import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'login.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class DoctorPage extends StatefulWidget {
  const DoctorPage({super.key});
  @override
  State<DoctorPage> createState() => _DoctorPageState();
}

class _DoctorPageState extends State<DoctorPage> with TickerProviderStateMixin {
  late TabController _tabController;
  final User? user = FirebaseAuth.instance.currentUser;

  final nameController = TextEditingController();
  final specialtyController = TextEditingController();
  final List<String> specialties = [
    "Cardiologist",
    "Dentist",
    "Dermatologist",
    "Pediatrician",
    "Neurologist",
  ];

  String doctorName = "Doctor";

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _loadDoctorName();
  }

  Future<void> _loadDoctorName() async {
    if (user == null) return;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .get();
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>?;
        if (data != null &&
            data['name'] != null &&
            (data['name'] as String).isNotEmpty) {
          setState(() {
            doctorName = data['name'];
          });
          return;
        }
      }
      if (user!.displayName != null && user!.displayName!.isNotEmpty) {
        setState(() {
          doctorName = user!.displayName!;
        });
      } else if (user!.email != null) {
        setState(() {
          doctorName = user!.email!.split('@').first;
        });
      }
    } catch (_) {
      // keep default doctorName
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    nameController.dispose();
    specialtyController.dispose();
    super.dispose();
  }

  Widget appointmentsTab() {
    if (user == null) return const Center(child: Text("User not logged in"));

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('appointments')
          .where('doctorId', isEqualTo: user!.uid)
          .orderBy('createdAt', descending: true)
          .snapshots(),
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

        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return const Center(child: Text("No appointments"));

        return ListView.builder(
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final docId = docs[index].id;

            return Card(
              margin: const EdgeInsets.all(10),
              color: Colors.grey.shade50,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.grey.shade300, width: 1),
              ),
              child: ListTile(
                title: Text(data['patientName'] ?? ''),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Time: ${data['time'] ?? 'N/A'}"),
                    Text("Status: ${data['status'] ?? ''}"),
                    if (data['paymentType'] != null)
                      Text("Payment: ${data['paymentType']}"),
                  ],
                ),
                trailing: data['status'] == 'pending'
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            icon: const Icon(Icons.check, color: Colors.green),
                            onPressed: () =>
                                respondToAppointment(docId, data, 'accepted'),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, color: Colors.red),
                            onPressed: () =>
                                respondToAppointment(docId, data, 'rejected'),
                          ),
                        ],
                      )
                    : null,
              ),
            );
          },
        );
      },
    );
  }

  Future<void> respondToAppointment(
    String docId,
    Map<String, dynamic> data,
    String status,
  ) async {
    await FirebaseFirestore.instance
        .collection('appointments')
        .doc(docId)
        .update({'status': status});

    await FirebaseFirestore.instance.collection('notifications').add({
      'receiverId': data['patientId'],
      'senderId': user!.uid,
      'type': status,
      'appointmentId': docId,
      'message': status == 'accepted'
          ? 'Your appointment was accepted'
          : 'Your appointment was rejected',
      'createdAt': FieldValue.serverTimestamp(),
    });

    if (status == 'accepted') {
      await FirebaseFirestore.instance.collection('payments').add({
        'appointmentId': docId,
        'doctorId': user!.uid,
        'patientId': data['patientId'],
        'patientEmail': data['patientEmail']?.isNotEmpty == true
            ? data['patientEmail']
            : 'unknown@example.com',
        'paymentType': data['paymentType']?.isNotEmpty == true
            ? data['paymentType']
            : 'Cash',
        'amount': data['amount'] ?? 2000,
        'status': 'pending',
        'createdAt': FieldValue.serverTimestamp(),
      });
    }
  }

  Widget paymentsTab() {
    if (user == null) return const Center(child: Text("User not logged in"));

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('payments')
          .where('doctorId', isEqualTo: user!.uid)
          .orderBy('createdAt', descending: true)
          .snapshots(),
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

        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return const Center(child: Text("No payments yet"));

        return ListView.builder(
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            return FutureBuilder<DocumentSnapshot>(
              future: FirebaseFirestore.instance
                  .collection('users')
                  .doc(data['patientId'])
                  .get(),
              builder: (context, patientSnapshot) {
                if (patientSnapshot.connectionState ==
                    ConnectionState.waiting) {
                  return const Card(
                    margin: EdgeInsets.all(10),
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    ),
                  );
                }

                String patientName = data['patientEmail'] ?? 'Unknown';
                if (patientSnapshot.hasData && patientSnapshot.data!.exists) {
                  final patientData =
                      patientSnapshot.data!.data() as Map<String, dynamic>?;
                  if (patientData != null && patientData['name'] != null) {
                    patientName = patientData['name'];
                  }
                }

                return Card(
                  margin: const EdgeInsets.all(10),
                  color: Colors.grey.shade50,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: ListTile(
                    title: Text("Patient: $patientName"),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Payment Type: ${data['paymentType']?.isNotEmpty == true ? data['paymentType'] : 'N/A'}",
                        ),
                        Text("Amount: ${data['amount'] ?? 0} DA"),
                        Text(
                          "Status: ${data['status']?.isNotEmpty == true ? data['status'] : 'pending'}",
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget notificationsTab() {
    if (user == null) return const Center(child: Text("User not logged in"));

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('notifications')
          .where('receiverId', isEqualTo: user!.uid)
          .orderBy('createdAt', descending: true)
          .snapshots(),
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

        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return const Center(child: Text("No notifications"));

        return ListView.builder(
          padding: const EdgeInsets.all(10),
          itemCount: docs.length,
          itemBuilder: (context, index) {
            final data = docs[index].data() as Map<String, dynamic>;
            final timestamp = data['createdAt'] as Timestamp?;
            final dateStr = timestamp != null
                ? "${timestamp.toDate().day}/${timestamp.toDate().month}/${timestamp.toDate().year} ${timestamp.toDate().hour}:${timestamp.toDate().minute.toString().padLeft(2, '0')}"
                : 'Unknown';

            return Card(
              elevation: 2,
              color: Colors.grey.shade50,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              margin: const EdgeInsets.symmetric(vertical: 6),
              child: ListTile(
                leading: const Icon(Icons.notifications, color: Colors.blue),
                title: Text(
                  data['message'] ?? '',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  dateStr,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget profileTab() {
    if (user == null) return const Center(child: Text("User not logged in"));

    return StreamBuilder<DocumentSnapshot>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(user!.uid)
          .snapshots(),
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

        final data = snapshot.data!.data() as Map<String, dynamic>?;

        if (data == null || data['name'] == null || data['specialty'] == null) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: "Full Name",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: specialties.contains(specialtyController.text)
                      ? specialtyController.text
                      : null,
                  decoration: InputDecoration(
                    labelText: "Specialty",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  items: specialties
                      .map(
                        (s) =>
                            DropdownMenuItem<String>(value: s, child: Text(s)),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      specialtyController.text = value;
                    }
                  },
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    if (nameController.text.trim().isEmpty ||
                        specialtyController.text.trim().isEmpty) {
                      return;
                    }

                    await FirebaseFirestore.instance
                        .collection('users')
                        .doc(user!.uid)
                        .set({
                          'name': nameController.text.trim(),
                          'specialty': specialtyController.text.trim(),
                          'role': 'doctor',
                          'email': user!.email,
                          'createdAt': FieldValue.serverTimestamp(),
                        }, SetOptions(merge: true));

                    nameController.clear();
                    specialtyController.clear();

                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Profile saved")),
                    );
                    _loadDoctorName();
                  },
                  child: const Text("Save Profile"),
                ),
                const SizedBox(height: 10),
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
          );
        }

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
                  CircleAvatar(
                    radius: 40,
                    child: Text(
                      (data['name'] as String).isNotEmpty
                          ? data['name'][0].toUpperCase()
                          : '?',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    data['name'] ?? '',
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    data['specialty'] ?? '',
                    style: const TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    data['email'] ?? user!.email ?? '',
                    style: const TextStyle(fontSize: 14),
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
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text(
          "DocTime",
          style: TextStyle(
            color: Colors.blue,
            fontWeight: FontWeight.bold,
            fontSize: 24,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          appointmentsTab(),
          paymentsTab(),
          notificationsTab(),
          profileTab(),
        ],
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: Colors.grey, width: 0.5)),
        ),
        child: TabBar(
          controller: _tabController,
          indicatorColor: Colors.blue,
          labelColor: Colors.blue,
          unselectedLabelColor: Colors.black,
          labelStyle: const TextStyle(fontSize: 13),
          unselectedLabelStyle: const TextStyle(fontSize: 13),
          labelPadding: const EdgeInsets.symmetric(horizontal: 8),
          tabs: const [
            Tab(
              height: 52,
              icon: Icon(Icons.dashboard, size: 18),
              text: "Appointments",
            ),
            Tab(
              height: 52,
              icon: Icon(Icons.payment, size: 18),
              text: "Payments",
            ),
            Tab(
              height: 52,
              icon: Icon(Icons.notifications, size: 18),
              text: "Notifications",
            ),
            Tab(
              height: 52,
              icon: FaIcon(FontAwesomeIcons.user, size: 18),
              text: "Profile",
            ),
          ],
        ),
      ),
    );
  }
}
