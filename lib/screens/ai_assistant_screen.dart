import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'document_attachment_screen.dart';
import '../services/ai_service.dart';
import '../providers/app_provider.dart';
import '../models/document_item.dart';

class _ChatMessage {
  final bool isUser;
  final String text;
  final String? docName;
  final bool isError;

  const _ChatMessage({required this.isUser, required this.text, this.docName, this.isError = false});
}

class AiAssistantScreen extends StatefulWidget {
  const AiAssistantScreen({super.key});

  @override
  State<AiAssistantScreen> createState() => _AiAssistantScreenState();
}

class _AiAssistantScreenState extends State<AiAssistantScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final TextEditingController _promptController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  final List<_ChatMessage> _messages = [];
  final List<AiTurn> _history = [];
  bool _isLoading = false;
  String? _selectedAttachedDocId;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _promptController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  /// تنظيف رموز الماركداون (** و # و *) عشان الرد يتقرا بشكل نضيف
  String _clean(String text) {
    var t = text.replaceAll('**', '');
    t = t.replaceAllMapped(RegExp(r'^\s*#{1,6}\s*', multiLine: true), (m) => '');
    t = t.replaceAllMapped(RegExp(r'^\s*[\*\-]\s+', multiLine: true), (m) => '• ');
    return t.trim();
  }

  AiTurn _buildTurn(String text, DocumentItem? doc) {
    if (doc == null) {
      return AiTurn(role: 'user', text: text);
    }
    final name = doc.name;
    final lower = name.toLowerCase();
    String? mime;
    if (lower.endsWith('.pdf')) {
      mime = 'application/pdf';
    } else if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) {
      mime = 'image/jpeg';
    } else if (lower.endsWith('.png')) {
      mime = 'image/png';
    }

    if (mime != null && doc.originalBytes.length <= 10 * 1024 * 1024) {
      return AiTurn(
        role: 'user',
        text: 'المستند المرفق: $name\n\n$text',
        data: doc.originalBytes,
        mimeType: mime,
      );
    }

    if (lower.endsWith('.txt')) {
      try {
        var content = utf8.decode(doc.originalBytes);
        if (content.length > 30000) content = content.substring(0, 30000);
        return AiTurn(role: 'user', text: 'محتوى المستند ($name):\n$content\n\n$text');
      } catch (_) {}
    }

    return AiTurn(
      role: 'user',
      text: 'ملاحظة: المستند ($name) نوعه أو حجمه مش مدعوم لقراءة المحتوى، والمتاح اسمه وحجمه (${doc.formattedSize}) فقط.\n\n$text',
    );
  }

  Future<void> _send() async {
    final text = _promptController.text.trim();
    DocumentItem? doc;
    if (_selectedAttachedDocId != null) {
      final docs = context.read<AppProvider>().documents;
      for (final d in docs) {
        if (d.id == _selectedAttachedDocId) {
          doc = d;
          break;
        }
      }
    }
    if (text.isEmpty && doc == null) return;
    await _sendInternal(text.isEmpty ? 'حلل هذا المستند ولخّصه لي' : text, doc);
  }

  Future<void> _sendInternal(String text, DocumentItem? doc) async {
    if (_isLoading) return;
    final turn = _buildTurn(text, doc);

    setState(() {
      _messages.add(_ChatMessage(isUser: true, text: text, docName: doc?.name));
      _promptController.clear();
      _selectedAttachedDocId = null;
      _isLoading = true;
    });
    _scrollToEnd();

    // آخر 20 رسالة بس، وتبدأ برسالة من المستخدم
    var recent = [..._history, turn];
    if (recent.length > 20) recent = recent.sublist(recent.length - 20);
    while (recent.isNotEmpty && recent.first.role != 'user') {
      recent = recent.sublist(1);
    }

    final reply = await AiService.generateChat(recent);
    if (!mounted) return;

    setState(() {
      _messages.add(_ChatMessage(isUser: false, text: reply.text, isError: !reply.ok));
      if (reply.ok) {
        _history.add(turn);
        _history.add(AiTurn(role: 'model', text: reply.text));
      }
      _isLoading = false;
    });
    _scrollToEnd();
  }

  Future<void> _analyzeDocumentWithoutOpening(DocumentItem doc) async {
    if (_tabController.index != 0) {
      _tabController.animateTo(0);
    }
    await _sendInternal('حلل وخلّص هذا المستند بشكل سريع واحترافي', doc);
  }

  void _newChat() {
    setState(() {
      _messages.clear();
      _history.clear();
      _selectedAttachedDocId = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Container(
          color: const Color(0xFF1E1E1E),
          child: TabBar(
            controller: _tabController,
            indicatorColor: const Color(0xFF3B82F6),
            labelColor: const Color(0xFF3B82F6),
            unselectedLabelColor: Colors.grey,
            tabs: const [
              Tab(icon: Icon(Icons.chat_bubble_outline), text: 'المحادثة'),
              Tab(icon: Icon(Icons.attach_file), text: 'إرفاق المستندات'),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              _buildChatTab(),
              DocumentAttachmentScreen(
                onAnalyzeWithoutOpening: _analyzeDocumentWithoutOpening,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildChatTab() {
    final provider = context.watch<AppProvider>();
    return Column(
      children: [
        if (_messages.isNotEmpty)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: _isLoading ? null : _newChat,
              icon: const Icon(Icons.add_comment, size: 18),
              label: const Text('محادثة جديدة'),
            ),
          ),
        Expanded(
          child: _messages.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'اكتب سؤالك أو طلبك في الخانة تحت، وكمّل الحوار براحتك.\nتقدر كمان تختار مستند مرفق (صورة أو PDF) والذكاء الاصطناعي يقراه ويحلله.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey, fontSize: 13, height: 1.5),
                    ),
                  ),
                )
              : ListView.builder(
                  controller: _scrollController,
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  itemCount: _messages.length + (_isLoading ? 1 : 0),
                  itemBuilder: (context, index) {
                    if (index == _messages.length) {
                      return _buildTyping();
                    }
                    return _buildBubble(_messages[index]);
                  },
                ),
        ),
        if (provider.documents.isNotEmpty) _buildAttachRow(provider),
        _buildInputBar(),
      ],
    );
  }

  Widget _buildTyping() {
    return Align(
      alignment: AlignmentDirectional.centerEnd,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFF1E293B),
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 10),
            Text('جاري التفكير...', style: TextStyle(color: Colors.grey, fontSize: 13)),
          ],
        ),
      ),
    );
  }

  Widget _buildBubble(_ChatMessage m) {
    final maxWidth = MediaQuery.of(context).size.width * 0.86;
    final shown = m.isUser ? m.text : _clean(m.text);
    Color bg = m.isUser ? const Color(0xFF1D4ED8) : const Color(0xFF1E293B);
    if (m.isError) bg = const Color(0xFF7F1D1D);

    return Align(
      alignment: m.isUser ? AlignmentDirectional.centerStart : AlignmentDirectional.centerEnd,
      child: Container(
        constraints: BoxConstraints(maxWidth: maxWidth),
        margin: const EdgeInsets.symmetric(vertical: 4),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (m.docName != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.attach_file, size: 14, color: Colors.white70),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text(
                        m.docName!,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12, color: Colors.white70),
                      ),
                    ),
                  ],
                ),
              ),
            SelectableText(shown, style: const TextStyle(fontSize: 14, height: 1.5)),
            if (!m.isUser && !m.isError)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: InkWell(
                  onTap: () {
                    Clipboard.setData(ClipboardData(text: shown));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('تم نسخ الرد')),
                    );
                  },
                  child: const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Icon(Icons.copy, size: 16, color: Colors.white54),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildAttachRow(AppProvider provider) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
      child: Row(
        children: [
          const Icon(Icons.description, size: 18, color: Color(0xFF3B82F6)),
          const SizedBox(width: 8),
          Expanded(
            child: DropdownButton<String?>(
              isExpanded: true,
              value: _selectedAttachedDocId,
              hint: const Text('إرفاق مستند مع الرسالة (اختياري)', style: TextStyle(fontSize: 12)),
              underline: const SizedBox(),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('بدون مستند', style: TextStyle(fontSize: 12)),
                ),
                ...provider.documents.map((d) => DropdownMenuItem<String?>(
                      value: d.id,
                      child: Text(d.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
                    )),
              ],
              onChanged: (val) => setState(() => _selectedAttachedDocId = val),
            ),
          ),
          if (_selectedAttachedDocId != null)
            IconButton(
              icon: const Icon(Icons.clear, size: 18, color: Colors.redAccent),
              onPressed: () => setState(() => _selectedAttachedDocId = null),
              tooltip: 'إلغاء إرفاق المستند',
            ),
        ],
      ),
    );
  }

  Widget _buildInputBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      decoration: const BoxDecoration(
        color: Color(0xFF1E1E1E),
        border: Border(top: BorderSide(color: Colors.white12)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: TextField(
              controller: _promptController,
              minLines: 1,
              maxLines: 5,
              keyboardType: TextInputType.multiline,
              decoration: InputDecoration(
                hintText: 'اكتب رسالتك هنا...',
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(24)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              color: _isLoading ? Colors.grey.shade700 : const Color(0xFF10B981),
              shape: BoxShape.circle,
            ),
            child: IconButton(
              tooltip: 'إرسال',
              onPressed: _isLoading ? null : _send,
              icon: const Icon(Icons.send, color: Colors.white),
            ),
          ),
        ],
      ),
    );
  }
}
