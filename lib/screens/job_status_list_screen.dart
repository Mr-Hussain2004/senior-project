import 'package:flutter/material.dart';
import '../models/job.dart';
import 'job_detail_screen.dart';

class JobStatusListScreen extends StatelessWidget {
  final String title;
  final List<Job> jobs;

  const JobStatusListScreen({
    super.key,
    required this.title,
    required this.jobs,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.indigo,
        foregroundColor: Colors.white,
      ),
      body:
          jobs.isEmpty
              ? const Center(child: Text("لا توجد مهام في هذه القائمة"))
              : ListView.builder(
                padding: const EdgeInsets.all(12),
                itemCount: jobs.length,
                itemBuilder: (context, index) {
                  final job = jobs[index];
                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      leading: Icon(
                        Icons.work,
                        color:
                            job.status == "Completed"
                                ? Colors.green
                                : Colors.orange,
                      ),
                      title: Text(
                        job.title,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(job.customerName),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => JobDetailScreen(job: job),
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
    );
  }
}
