import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/ticket_provider.dart';
import '../models/user.dart';

class SubmitConcernScreen extends StatefulWidget {
  const SubmitConcernScreen({super.key});

  @override
  State<SubmitConcernScreen> createState() => _SubmitConcernScreenState();
}

class _SubmitConcernScreenState extends State<SubmitConcernScreen> {
    bool _isDescriptionRelated(String category, String description) {
      final normalized = description.toLowerCase();
      if (category == 'Academic') {
        return normalized.contains('exam') || normalized.contains('quiz') ||
            normalized.contains('assignment') || normalized.contains('project') ||
            normalized.contains('attendance') || normalized.contains('permission') ||
            normalized.contains('absence') || normalized.contains('test') ||
            normalized.contains('grade') || normalized.contains('failed') ||
            normalized.contains('review') || normalized.contains('academic');
      } else if (category == 'Financial') {
        return normalized.contains('financial') || normalized.contains('tuition') ||
            normalized.contains('fee') || normalized.contains('payment') ||
            normalized.contains('scholarship') || normalized.contains('grant') ||
            normalized.contains('aid') || normalized.contains('budget') ||
            normalized.contains('money') || normalized.contains('expense') ||
            normalized.contains('loan') || normalized.contains('debt') ||
            normalized.contains('borrow');
      } else if (category == 'Welfare') {
        return normalized.contains('welfare') || normalized.contains('counseling') ||
            normalized.contains('mental') || normalized.contains('stress') ||
            normalized.contains('anxiety') || normalized.contains('bullying') ||
            normalized.contains('harassment') || normalized.contains('abuse') ||
            normalized.contains('personal') || normalized.contains('family') ||
            normalized.contains('relationship') || normalized.contains('emergency');
      }
      return true;
    }
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  String _selectedCategory = 'Academic';
  bool _isAnonymous = false;
  final List<XFile> _attachments = [];
  bool _isSubmitting = false;

  final List<String> _categories = ['Academic', 'Financial', 'Welfare'];

  Future<void> _pickAttachment() async {
    final ImagePicker picker = ImagePicker();
    final List<XFile> images = await picker.pickMultiImage();

    if (images.isNotEmpty) {
      setState(() {
        _attachments.addAll(images);
      });
    }
  }

  Future<void> _removeAttachment(int index) async {
    setState(() {
      _attachments.removeAt(index);
    });
  }

  Future<void> _submitConcern() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final ticketProvider =
          Provider.of<TicketProvider>(context, listen: false);
      final AppUser? student = authProvider.currentUser;

      if (student == null) throw Exception('Not logged in');

      final String ticketId = await ticketProvider.createTicket(
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim(),
        category: _selectedCategory,
        isAnonymous: _isAnonymous,
        attachments: [],
        student: student,
      );

      if (_attachments.isNotEmpty) {
        ticketProvider.uploadAttachments(_attachments).then((urls) {
          ticketProvider.updateTicketAttachments(ticketId, urls);
        }).catchError((error) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Attachment upload failed: $error'),
                backgroundColor: Colors.orange,
              ),
            );
          }
        });
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('✅ Concern submitted!'),
              backgroundColor: Colors.green),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('❌ Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Submit Concern',
            style: TextStyle(fontWeight: FontWeight.bold)),
        backgroundColor: Colors.blue,
        foregroundColor: Colors.white,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Info Card
              Card(
                color: Colors.blue.shade50,
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, color: Colors.blue),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Your concern will be routed to the appropriate department.',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Category
              DropdownButtonFormField<String>(
                initialValue: _selectedCategory,
                decoration: InputDecoration(
                  labelText: 'Category',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                ),
                items: _categories.map((cat) {
                  return DropdownMenuItem(value: cat, child: Text(cat));
                }).toList(),
                onChanged: (v) => setState(() => _selectedCategory = v!),
              ),
              const SizedBox(height: 16),

              // Title
              TextFormField(
                controller: _titleController,
                decoration: InputDecoration(
                  labelText: 'Title',
                  hintText: 'Brief summary of your concern',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                ),
                validator: (v) => v!.isEmpty ? 'Enter title' : null,
              ),
              const SizedBox(height: 16),

              // Description
              TextFormField(
                controller: _descriptionController,
                maxLines: 5,
                decoration: InputDecoration(
                  labelText: 'Description',
                  hintText: 'Provide detailed information...',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                ),
                validator: (v) {
                  if (v == null || v.isEmpty) return 'Enter description';
                  if (!_isDescriptionRelated(_selectedCategory, v)) {
                    return 'Description does not match the selected category. Please provide a valid concern.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Anonymous Option
              Container(
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: SwitchListTile(
                  title: const Text('Submit Anonymously'),
                  subtitle: const Text('Your name will be hidden from staff'),
                  value: _isAnonymous,
                  onChanged: (v) => setState(() => _isAnonymous = v),
                  activeThumbColor: Colors.blue,
                ),
              ),
              const SizedBox(height: 16),

              // Attachments
              Container(
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('Attachments',
                          style: TextStyle(fontWeight: FontWeight.w500)),
                    ),
                    if (_attachments.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Wrap(
                          spacing: 8,
                          children: _attachments.asMap().entries.map((entry) {
                            int index = entry.key;
                            XFile file = entry.value;
                            return Chip(
                              label: Text(file.name, maxLines: 1),
                              onDeleted: () => _removeAttachment(index),
                            );
                          }).toList(),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: ElevatedButton.icon(
                        onPressed: _pickAttachment,
                        icon: const Icon(Icons.attach_file, size: 18),
                        label: const Text('Add Files'),
                        style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.grey),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Submit Button
              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  onPressed: _isSubmitting ? null : _submitConcern,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  child: _isSubmitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text('SUBMIT CONCERN',
                          style: TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }
}
