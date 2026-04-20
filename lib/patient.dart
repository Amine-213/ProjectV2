import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'login.dart';
import 'notification.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';

class PatientPage extends StatefulWidget {
  const PatientPage({super.key});

  @override
  State<PatientPage> createState() => _PatientPageState();
}

class _PatientPageState extends State<PatientPage>
    with TickerProviderStateMixin {
  late TabController _tabController;
  User? user = FirebaseAuth.instance.currentUser;

  final List<String> categories = [
    "Cardiologist",
    "Dentist",
    "Dermatologist",
    "Pediatrician",
    "Neurologist",
  ];

  String? selectedCategory;
  Stream<QuerySnapshot>? doctorStream;

  final nameController = TextEditingController();
  final ageController = TextEditingController();

  final doctorSearchController = TextEditingController();
  String doctorSearchText = "";

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    nameController.dispose();
    ageController.dispose();
    doctorSearchController.dispose();
    super.dispose();
  }

  IconData getCategoryIcon(String category) {
    switch (category) {
      case "Dentist":
        return FontAwesomeIcons.tooth;
      case "Cardiologist":
        return FontAwesomeIcons.heartPulse;
      case "Dermatologist":
        return FontAwesomeIcons.handDots;
      case "Pediatrician":
        return FontAwesomeIcons.baby;
      case "Neurologist":
        return FontAwesomeIcons.brain;
      default:
        return Icons.local_hospital;
    }
  }

  Widget categoryTab() {
    if (selectedCategory == null) {
      return Padding(
        padding: const EdgeInsets.all(16),
        child: GridView.builder(
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 20,
            crossAxisSpacing: 20,
            childAspectRatio: 1,
          ),
          itemCount: categories.length,
          itemBuilder: (context, index) {
            final category = categories[index];
            return GestureDetector(
              onTap: () {
                setState(() {
                  selectedCategory = category;
                  doctorSearchController.clear();
                  doctorSearchText = "";
                  doctorStream = FirebaseFirestore.instance
                      .collection('users')
                      .where('role', isEqualTo: 'doctor')
                      .where('specialty', isEqualTo: category)
                      .snapshots();
                });
              },
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 80,
                      height: 80,
                      decoration: const BoxDecoration(
                        color: Colors.blue,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black26,
                            blurRadius: 5,
                            offset: Offset(2, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        getCategoryIcon(category),
                        color: Colors.white,
                        size: 40,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      category,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Colors.black87,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      );
    }

    return Column(
      children: [
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => setState(() {
                selectedCategory = null;
                doctorSearchController.clear();
                doctorSearchText = "";
              }),
            ),
            Text(
              selectedCategory!,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: TextField(
            controller: doctorSearchController,
            decoration: InputDecoration(
              hintText: "Search doctor by name...",
              prefixIcon: const Icon(Icons.search),
              suffixIcon: doctorSearchText.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        setState(() {
                          doctorSearchController.clear();
                          doctorSearchText = "";
                        });
                      },
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onChanged: (value) {
              setState(() {
                doctorSearchText = value.trim().toLowerCase();
              });
            },
          ),
        ),
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: doctorStream,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return const Center(child: Text("Error loading doctors"));
              }
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              final docs = snapshot.data?.docs ?? [];
              final filteredDocs = docs.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final doctorName = (data['name'] ?? "")
                    .toString()
                    .toLowerCase();
                return doctorSearchText.isEmpty ||
                    doctorName.contains(doctorSearchText);
              }).toList();

              if (filteredDocs.isEmpty) {
                return const Center(child: Text("No doctors found"));
              }

              return ListView.builder(
                itemCount: filteredDocs.length,
                itemBuilder: (context, index) {
                  final data =
                      filteredDocs[index].data() as Map<String, dynamic>;
                  return ListTile(
                    title: Text(data['name'] ?? ""),
                    subtitle: Text(data['specialty'] ?? ""),
                    onTap: () => bookAppointment(data, filteredDocs[index].id),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }

  Widget appointmentsTab() {
    if (user == null) return const Center(child: Text("User not logged in"));

    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance
          .collection('appointments')
          .where('patientId', isEqualTo: user!.uid)
          .orderBy('createdAt', descending: true)
          .snapshots(),
      builder: (context, snapshot) {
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

            bool showPayButton =
                data['status'] == 'accepted' && data['paymentStatus'] != 'paid';

            return Card(
              margin: const EdgeInsets.all(10),
              color: Colors.grey.shade50,
              child: ListTile(
                title: Text(data['doctorName'] ?? ""),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text("Time: ${data['time']?.substring(0, 16) ?? 'N/A'}"),
                    Text("Status: ${data['status'] ?? ''}"),
                    if (data['paymentType'] != null)
                      Text("Payment: ${data['paymentType']}"),
                  ],
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.red),
                      onPressed: () async {
                        await FirebaseFirestore.instance
                            .collection('appointments')
                            .doc(docId)
                            .delete();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text("Appointment cancelled"),
                          ),
                        );
                      },
                    ),
                    if (showPayButton)
                      IconButton(
                        icon: const Icon(Icons.payment, color: Colors.green),
                        onPressed: () => payAppointment(docId, data),
                      ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void payAppointment(String appointmentId, Map<String, dynamic> data) async {
    showDialog(
      context: context,
      builder: (context) {
        String? paymentType;

        return StatefulBuilder(
          builder: (context, setStateDialog) {
            return AlertDialog(
              title: const Text("Choose Payment Type"),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RadioListTile<String>(
                    title: const Text("Cash"),
                    value: "cash",
                    groupValue: paymentType,
                    onChanged: (value) =>
                        setStateDialog(() => paymentType = value),
                  ),
                  RadioListTile<String>(
                    title: const Text("Online"),
                    value: "online",
                    groupValue: paymentType,
                    onChanged: (value) =>
                        setStateDialog(() => paymentType = value),
                  ),
                  if (paymentType == "online")
                    const Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Text(
                        "Fixed Amount: 2000 DA",
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () async {
                    if (paymentType == null) return;

                    final user = FirebaseAuth.instance.currentUser;
                    if (user == null) return;

                    // 1️⃣ Update appointment with payment info
                    await FirebaseFirestore.instance
                        .collection('appointments')
                        .doc(appointmentId)
                        .update({
                          'paymentType': paymentType,
                          'paymentStatus': 'paid',
                        });

                    // 2️⃣ Record payment
                    await FirebaseFirestore.instance
                        .collection('payments')
                        .add({
                          'appointmentId': appointmentId,
                          'patientEmail': user.email,
                          'doctorId': data['doctorId'],
                          'patientId': user.uid,
                          'paymentType': paymentType,
                          'amount': paymentType == "online" ? 2000 : null,
                          'createdAt': FieldValue.serverTimestamp(),
                        });

                    // 3️⃣ Notification for the doctor
                    await FirebaseFirestore.instance
                        .collection('notifications')
                        .add({
                          'receiverId': data['doctorId'],
                          'senderId': user.uid,
                          'type': paymentType,
                          'appointmentId': appointmentId,
                          'message':
                              "New payment: ${paymentType == "online" ? "2000 DA" : "Cash"}",
                          'createdAt': FieldValue.serverTimestamp(),
                          'adminVisible': true,
                        });

                    // 4️⃣ Notification for the patient (reminder)
                    DateTime appointmentDate;
                    if (data['time'] is String) {
                      appointmentDate = DateTime.parse(data['time']);
                    } else if (data['time'] is Timestamp) {
                      appointmentDate = (data['time'] as Timestamp).toDate();
                    } else {
                      appointmentDate = DateTime.now();
                    }

                    final formattedDate =
                        "${appointmentDate.day.toString().padLeft(2, '0')}/"
                        "${appointmentDate.month.toString().padLeft(2, '0')}/"
                        "${appointmentDate.year} "
                        "${appointmentDate.hour.toString().padLeft(2, '0')}:"
                        "${appointmentDate.minute.toString().padLeft(2, '0')}";

                    await FirebaseFirestore.instance
                        .collection('notifications')
                        .add({
                          'receiverId': user.uid, // patient UID
                          'senderId': 'system', // optional
                          'type': 'reminder',
                          'appointmentId': appointmentId,
                          'message':
                              "Payment Successful! Reminder: Your appointment is on $formattedDate",
                          'createdAt': FieldValue.serverTimestamp(),
                          'adminVisible': true, // make sure patient can read
                        });

                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text("Payment recorded successfully"),
                      ),
                    );
                  },
                  child: const Text("Confirm"),
                ),
              ],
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
        if (!snapshot.hasData) {
          return const Center(child: CircularProgressIndicator());
        }

        final data = snapshot.data!.data() as Map<String, dynamic>?;

        if (data == null || data['name'] == null) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    labelText: "Name",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: ageController,
                  decoration: InputDecoration(
                    labelText: "Age",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  keyboardType: TextInputType.number,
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
                    if (nameController.text.isEmpty ||
                        ageController.text.isEmpty) {
                      return;
                    }
                    await FirebaseFirestore.instance
                        .collection('users')
                        .doc(user!.uid)
                        .set({
                          'name': nameController.text,
                          'age': ageController.text,
                          'role': 'patient',
                          'email': user!.email,
                          'createdAt': FieldValue.serverTimestamp(),
                        });
                    nameController.clear();
                    ageController.clear();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text("Profile saved")),
                    );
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
                  const Icon(Icons.person, size: 80, color: Colors.blue),
                  const SizedBox(height: 10),
                  Text(
                    data['name'] ?? "",
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    "Age: ${data['age'] ?? ""}",
                    style: const TextStyle(fontSize: 16, color: Colors.grey),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Email: ${data['email'] ?? ""}",
                    style: const TextStyle(fontSize: 16, color: Colors.grey),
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

  void bookAppointment(Map<String, dynamic> doctor, String doctorId) async {
    if (user == null) return;

    final existing = await FirebaseFirestore.instance
        .collection('appointments')
        .where('patientId', isEqualTo: user!.uid)
        .where('doctorId', isEqualTo: doctorId)
        .get();

    if (existing.docs.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("You already have an appointment with this doctor"),
        ),
      );
      return;
    }

    final ValueNotifier<DateTime?> selectedDate = ValueNotifier(null);
    final ValueNotifier<TimeOfDay?> selectedTime = ValueNotifier(null);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        bool isSaving = false;

        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Text("Book with Dr. ${doctor['name']}"),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: 320,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text(
                        "Choose your appointment date and time",
                        style: TextStyle(color: Colors.black54),
                      ),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final now = DateTime.now();
                                  DateTime today = DateTime(
                                    now.year,
                                    now.month,
                                    now.day,
                                  );

                                  // Ensure initialDate is NOT Sunday
                                  if (today.weekday == DateTime.sunday) {
                                    today = today.add(
                                      const Duration(days: 1),
                                    ); // move to Monday
                                  }

                                  final picked = await showDatePicker(
                                    context: context,
                                    firstDate: today,
                                    lastDate: DateTime(2030),
                                    initialDate: today,

                                    selectableDayPredicate: (day) =>
                                        day.weekday >= DateTime.monday &&
                                        day.weekday <= DateTime.saturday,

                                    builder: (context, child) {
                                      return Theme(
                                        data: Theme.of(context).copyWith(
                                          colorScheme: const ColorScheme.light(
                                            primary: Colors.blue,
                                            onPrimary: Colors.white,
                                            onSurface: Colors.black,
                                          ),
                                          textButtonTheme: TextButtonThemeData(
                                            style: TextButton.styleFrom(
                                              foregroundColor: Colors.blue,
                                            ),
                                          ),
                                        ),

                                        // FIX: avoid crash
                                        child: child ?? const SizedBox(),
                                      );
                                    },
                                  );
                                  if (picked != null) {
                                    selectedDate.value = picked;
                                  }
                                },
                          icon: const Icon(Icons.calendar_today),
                          label: const Text("Select Date"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  final picked = await showTimePicker(
                                    context: context,
                                    initialTime: const TimeOfDay(
                                      hour: 8,
                                      minute: 0,
                                    ),
                                    builder: (context, child) {
                                      return Theme(
                                        data: Theme.of(context).copyWith(
                                          colorScheme: const ColorScheme.light(
                                            primary: Colors.blue,
                                            onPrimary: Colors.white,
                                            onSurface: Colors.black,
                                          ),
                                          timePickerTheme:
                                              const TimePickerThemeData(
                                                hourMinuteColor: Color(
                                                  0xFFE3F2FD,
                                                ),
                                                hourMinuteTextColor:
                                                    Colors.blue,
                                                dialHandColor: Colors.blue,
                                                dialBackgroundColor: Color(
                                                  0xFFE3F2FD,
                                                ),
                                                entryModeIconColor: Colors.blue,
                                              ),
                                          textButtonTheme: TextButtonThemeData(
                                            style: TextButton.styleFrom(
                                              foregroundColor: Colors.blue,
                                            ),
                                          ),
                                        ),
                                        child: child!,
                                      );
                                    },
                                  );

                                  if (picked != null) {
                                    if (picked.hour < 8 || picked.hour > 16) {
                                      showDialog(
                                        context: context,
                                        builder: (_) => AlertDialog(
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              14,
                                            ),
                                          ),
                                          title: const Text(
                                            "Invalid time",
                                            style: TextStyle(
                                              color: Colors.blue,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          content: const Text(
                                            "Select time between 08:00 and 16:00",
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(context),
                                              child: const Text(
                                                "OK",
                                                style: TextStyle(
                                                  color: Colors.blue,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                      return;
                                    }
                                    selectedTime.value = picked;
                                  }
                                },
                          icon: const Icon(Icons.access_time),
                          label: const Text("Select Time"),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ValueListenableBuilder<DateTime?>(
                              valueListenable: selectedDate,
                              builder: (context, date, _) {
                                return Row(
                                  children: [
                                    const Icon(
                                      Icons.event,
                                      size: 18,
                                      color: Colors.blue,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        date == null
                                            ? "No date selected"
                                            : "Date: ${date.day}/${date.month}/${date.year}",
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                            const SizedBox(height: 10),
                            ValueListenableBuilder<TimeOfDay?>(
                              valueListenable: selectedTime,
                              builder: (context, time, _) {
                                return Row(
                                  children: [
                                    const Icon(
                                      Icons.schedule,
                                      size: 18,
                                      color: Colors.blue,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        time == null
                                            ? "No time selected"
                                            : "Time: ${time.format(context)}",
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSaving
                      ? null
                      : () => Navigator.pop(dialogContext),
                  child: const Text(
                    "Cancel",
                    style: TextStyle(color: Colors.blue),
                  ),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.blue,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: isSaving
                      ? null
                      : () async {
                          if (selectedDate.value == null ||
                              selectedTime.value == null) {
                            showDialog(
                              context: context,
                              builder: (_) => AlertDialog(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                title: const Text(
                                  "Missing information",
                                  style: TextStyle(
                                    color: Colors.blue,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                content: const Text(
                                  "Please select both date and time",
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text(
                                      "OK",
                                      style: TextStyle(color: Colors.blue),
                                    ),
                                  ),
                                ],
                              ),
                            );
                            return;
                          }

                          setDialogState(() => isSaving = true);

                          try {
                            final dateTime = DateTime(
                              selectedDate.value!.year,
                              selectedDate.value!.month,
                              selectedDate.value!.day,
                              selectedTime.value!.hour,
                              selectedTime.value!.minute,
                            );

                            final appointmentRef = await FirebaseFirestore
                                .instance
                                .collection('appointments')
                                .add({
                                  'patientId': user!.uid,
                                  'doctorId': doctorId,
                                  'doctorName': 'Dr. ${doctor['name']}',
                                  'patientName': user!.email,
                                  'time': dateTime.toIso8601String(),
                                  'status': 'pending',
                                  'paymentStatus': 'unpaid',
                                  'createdAt': FieldValue.serverTimestamp(),
                                });

                            try {
                              await FirebaseFirestore.instance
                                  .collection('notifications')
                                  .add({
                                    'receiverId': doctorId,
                                    'senderId': user!.uid,
                                    'type': 'appointment',
                                    'appointmentId': appointmentRef.id,
                                    'message':
                                        'New appointment request from ${user!.email}',
                                    'createdAt': FieldValue.serverTimestamp(),
                                    'adminVisible': true,
                                  });
                            } catch (e) {
                              debugPrint("Notification write failed: $e");
                            }

                            if (!mounted) return;
                            Navigator.pop(dialogContext);
                            _tabController.index = 1;
                          } catch (e) {
                            setDialogState(() => isSaving = false);

                            if (!mounted) return;
                            showDialog(
                              context: context,
                              builder: (_) => AlertDialog(
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                title: const Text(
                                  "Error",
                                  style: TextStyle(
                                    color: Colors.blue,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                content: Text("Failed to book appointment: $e"),
                                actions: [
                                  TextButton(
                                    onPressed: () => Navigator.pop(context),
                                    child: const Text(
                                      "OK",
                                      style: TextStyle(color: Colors.blue),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text("Continue"),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          "Doctime",
          style: TextStyle(
            color: Colors.blue,
            fontWeight: FontWeight.bold,
            fontSize: 20,
          ),
        ),
        centerTitle: true,
        automaticallyImplyLeading: false,
        backgroundColor: Colors.white,
        actions: [
          IconButton(
            icon: const FaIcon(FontAwesomeIcons.bell, color: Colors.black),
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const NotificationPage()),
              );
            },
          ),
        ],
      ),
      body: TabBarView(
        controller: _tabController,
        children: [categoryTab(), appointmentsTab(), profileTab()],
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
              icon: FaIcon(FontAwesomeIcons.house, size: 18),
              text: "Home",
            ),
            Tab(
              height: 52,
              icon: FaIcon(FontAwesomeIcons.calendarDays, size: 18),
              text: "Appointments",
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
