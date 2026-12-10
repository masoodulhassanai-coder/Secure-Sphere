import 'package:flutter/material.dart';
import '../theme/custom_colors.dart';
import '../services/cve_service.dart';
import '../widgets/custom_alert.dart';
import '../widgets/custom_loader.dart';
import '../widgets/smooth_page_route.dart';
import 'cve_details_screen.dart';

class CveScreen extends StatefulWidget {
  const CveScreen({super.key});

  @override
  State<CveScreen> createState() => _CveScreenState();
}

class _CveScreenState extends State<CveScreen> {
  final _keywordController = TextEditingController();
  final _cveService = CveService();

  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasSearched = false;
  bool _isKeywordEmpty = true;

  List<Map<String, dynamic>> _results = [];
  int _totalResults = 0;
  int _currentPage = 0;

  final int _itemsPerPage = 4;

  String? _selectedSeverity;
  int? _selectedTimeRange;

  int _requestId = 0;
  bool _disposed = false;

  static const List<Map<String, dynamic>> _severityOptions = [
    {'label': 'All Severities', 'value': null},
    {'label': 'Low',            'value': 'LOW'},
    {'label': 'Medium',         'value': 'MEDIUM'},
    {'label': 'High',           'value': 'HIGH'},
    {'label': 'Critical',       'value': 'CRITICAL'},
  ];

  static const List<Map<String, dynamic>> _timeOptions = [
    {'label': 'All Time',      'value': null},
    {'label': 'Last 7 days',   'value': 7},
    {'label': 'Last 30 days',  'value': 30},
    {'label': 'Last 90 days',  'value': 90},
    {'label': 'Last 120 days', 'value': 120},
  ];

  bool get _hasMore => _results.length < _totalResults;

  Future<void> _searchCves({bool isLoadMore = false}) async {
    if (isLoadMore && _isLoadingMore) return;

    final keyword = _keywordController.text.trim();
    if (keyword.isEmpty) {
      if (!isLoadMore && mounted) {
        CustomAlert.show(
          context,
          message: "Please enter a software name.",
          type: 'warning',
        );
      }
      return;
    }

    final runId = ++_requestId;

    if (!isLoadMore) {
      FocusScope.of(context).unfocus();
      setState(() {
        _isLoading = true;
        _hasSearched = false;
        _results.clear();
        _currentPage = 0;
      });
    } else {
      setState(() => _isLoadingMore = true);
    }

    try {
      final startIndex = _currentPage * _itemsPerPage;

      DateTime? start;
      DateTime? end;
      if (_selectedTimeRange != null) {
        end = DateTime.now();
        start = end.subtract(Duration(days: _selectedTimeRange!));
      }

      final data = await _cveService.searchCves(
        keyword,
        startIndex,
        resultsPerPage: _itemsPerPage,
        severity: _selectedSeverity,
        pubStartDate: start,
        pubEndDate: end,
      );

      if (!mounted || _disposed || runId != _requestId) return;

      setState(() {
        _results.addAll(List<Map<String, dynamic>>.from(data['results']));
        _totalResults = data['totalResults'] ?? 0;
        _currentPage++;
        _hasSearched = true;
      });
    } catch (e) {
      if (!mounted || _disposed || runId != _requestId) return;
      if (!isLoadMore) {
        CustomAlert.show(context, message: e.toString(), type: 'error');
      }
    } finally {
      if (mounted && !_disposed && runId == _requestId) {
        setState(() {
          _isLoading = false;
          _isLoadingMore = false;
        });
      }
    }
  }

  void _onFilterChanged() {
    if (_keywordController.text.trim().isEmpty) {
      setState(() {
        _results.clear();
        _hasSearched = false;
        _totalResults = 0;
        _currentPage = 0;
      });
      return;
    }
    setState(() {
      _results.clear();
      _hasSearched = false;
      _totalResults = 0;
      _currentPage = 0;
    });
    _searchCves(isLoadMore: false);
  }

  void _clearInput() {
    _keywordController.clear();
    setState(() {
      _isKeywordEmpty = true;
      _hasSearched = false;
      _results.clear();
      _totalResults = 0;
      _currentPage = 0;
    });
  }

  @override
  void dispose() {
    _disposed = true;
    _requestId++;
    _keywordController.dispose();
    super.dispose();
  }

  Color _getSeverityColor(double score) {
    if (score >= 9.0) return const Color(0xFFD32F2F);
    if (score >= 7.0) return const Color(0xFFF57C00);
    if (score >= 4.0) return const Color(0xFFFFC107);
    if (score > 0) return const Color(0xFF388E3C);
    return SecureSphereColors.paleSlate;
  }

  String _getSeverityLabel(double score, String apiSeverity) {
    if (score >= 9.0) return 'CRITICAL';
    if (score >= 7.0) return 'HIGH';
    if (score >= 4.0) return 'MEDIUM';
    if (score > 0) return 'LOW';
    return apiSeverity.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: SecureSphereColors.inkBlack,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Text(
          'CVE LOOKUP',
          style: TextStyle(
            fontFamily: 'Orbitron',
            fontSize: 14,
            color: SecureSphereColors.white,
          ),
        ),
        iconTheme: const IconThemeData(color: SecureSphereColors.white),
      ),
      body: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: (_isLoading && _results.isEmpty)
            ? const CustomLoader(
          key: ValueKey('cve-loader'),
          state: LoaderState.loading,
        )
            : _buildContent(),
      ),
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      key: const ValueKey('cve-content'),
      padding: const EdgeInsets.all(24.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Search for known vulnerabilities in software or hardware.',
            style: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate,
              fontSize: 14,
            ),
          ),
          const SizedBox(height: 24),

          _buildTextField(),
          const SizedBox(height: 16),

          _buildFilterRow(),
          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              onPressed: () => _searchCves(isLoadMore: false),
              style: ElevatedButton.styleFrom(
                backgroundColor: SecureSphereColors.pacificBlue,
                foregroundColor: SecureSphereColors.inkBlack,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'SEARCH',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),

          const SizedBox(height: 32),

          if (_selectedSeverity != null || _selectedTimeRange != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 16),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  if (_selectedSeverity != null)
                    _buildFilterChip(
                      'Severity: $_selectedSeverity',
                          () {
                        setState(() => _selectedSeverity = null);
                        _onFilterChanged();
                      },
                    ),
                  if (_selectedTimeRange != null)
                    _buildFilterChip(
                      _timeOptions.firstWhere(
                            (o) => o['value'] == _selectedTimeRange,
                      )['label'] as String,
                          () {
                        setState(() => _selectedTimeRange = null);
                        _onFilterChanged();
                      },
                    ),
                ],
              ),
            ),

          if (_hasSearched) ...[
            if (_results.isEmpty)
              const Text(
                'No vulnerabilities found.',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.laserGreen,
                  fontSize: 14,
                ),
              )
            else ...[
              Text(
                'Showing ${_results.length} of $_totalResults vulnerabilities',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate.withValues(alpha: 0.8),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 16),

              AnimatedSize(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOut,
                alignment: Alignment.topCenter,
                child: ListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: _results.length,
                  itemBuilder: (context, index) {
                    final cve = _results[index];
                    final double score = (cve['score'] as num).toDouble();
                    final color = _getSeverityColor(score);
                    final label = _getSeverityLabel(score, cve['severity']);

                    return GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          SmoothPageRoute(
                            builder: (context) =>
                                CveDetailsScreen(cveId: cve['id']),
                          ),
                        );
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: SecureSphereColors.prussianBlue
                              .withValues(alpha: 0.3),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: color.withValues(alpha: 0.5),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment:
                              MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  cve['id'],
                                  style: const TextStyle(
                                    fontFamily: 'Orbitron',
                                    color: SecureSphereColors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: color.withValues(alpha: 0.2),
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    '${score.toStringAsFixed(1)} ($label)',
                                    style: TextStyle(
                                      fontFamily: 'Orbitron',
                                      color: color,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Text(
                              cve['description'],
                              style: const TextStyle(
                                fontFamily: 'Orbitron',
                                color: SecureSphereColors.paleSlate,
                                fontSize: 12,
                                height: 1.4,
                              ),
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              if (_hasMore) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton(
                    onPressed: _isLoadingMore
                        ? null
                        : () => _searchCves(isLoadMore: true),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(
                        color: SecureSphereColors.pacificBlue,
                        width: 1.5,
                      ),
                      foregroundColor: SecureSphereColors.pacificBlue,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      _isLoadingMore ? 'LOADING…' : 'LOAD MORE',
                      style: const TextStyle(
                        fontFamily: 'Orbitron',
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildFilterRow() {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'SEVERITY',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: SecureSphereColors.paleSlate.withValues(alpha: 0.2),
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String?>(
                    value: _selectedSeverity,
                    isExpanded: true,
                    dropdownColor: SecureSphereColors.prussianBlue,
                    style: const TextStyle(
                      fontFamily: 'Orbitron',
                      color: Colors.white,
                      fontSize: 12,
                    ),
                    icon: const Icon(
                      Icons.arrow_drop_down,
                      color: SecureSphereColors.paleSlate,
                      size: 18,
                    ),
                    items: _severityOptions.map((o) {
                      return DropdownMenuItem<String?>(
                        value: o['value'] as String?,
                        child: Text(
                          o['label'] as String,
                          style: TextStyle(
                            fontFamily: 'Orbitron',
                            color: _selectedSeverity == o['value']
                                ? SecureSphereColors.pacificBlue
                                : Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (v) {
                      setState(() => _selectedSeverity = v);
                      _onFilterChanged();
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PUBLISHED',
                style: TextStyle(
                  fontFamily: 'Orbitron',
                  color: SecureSphereColors.paleSlate,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.0,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: SecureSphereColors.paleSlate.withValues(alpha: 0.2),
                  ),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<int?>(
                    value: _selectedTimeRange,
                    isExpanded: true,
                    dropdownColor: SecureSphereColors.prussianBlue,
                    style: const TextStyle(
                      fontFamily: 'Orbitron',
                      color: Colors.white,
                      fontSize: 12,
                    ),
                    icon: const Icon(
                      Icons.arrow_drop_down,
                      color: SecureSphereColors.paleSlate,
                      size: 18,
                    ),
                    items: _timeOptions.map((o) {
                      return DropdownMenuItem<int?>(
                        value: o['value'] as int?,
                        child: Text(
                          o['label'] as String,
                          style: TextStyle(
                            fontFamily: 'Orbitron',
                            color: _selectedTimeRange == o['value']
                                ? SecureSphereColors.pacificBlue
                                : Colors.white,
                            fontSize: 12,
                          ),
                        ),
                      );
                    }).toList(),
                    onChanged: (v) {
                      setState(() => _selectedTimeRange = v);
                      _onFilterChanged();
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFilterChip(String label, VoidCallback onClear) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: SecureSphereColors.pacificBlue.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: SecureSphereColors.pacificBlue.withValues(alpha: 0.4),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.pacificBlue,
              fontSize: 11,
            ),
          ),
          const SizedBox(width: 4),
          GestureDetector(
            onTap: onClear,
            child: const Icon(
              Icons.close,
              color: SecureSphereColors.pacificBlue,
              size: 14,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'SOFTWARE NAME',
          style: TextStyle(
            fontFamily: 'Orbitron',
            color: SecureSphereColors.paleSlate,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _keywordController,
          style: const TextStyle(
            fontFamily: 'Orbitron',
            color: SecureSphereColors.white,
          ),
          onChanged: (value) {
            setState(() => _isKeywordEmpty = value.isEmpty);
          },
          onSubmitted: (_) => _searchCves(isLoadMore: false),
          decoration: InputDecoration(
            hintText: 'e.g., Apache, Log4j, Windows',
            hintStyle: TextStyle(
              fontFamily: 'Orbitron',
              color: SecureSphereColors.paleSlate.withValues(alpha: 0.5),
              fontSize: 14,
            ),
            filled: true,
            fillColor: SecureSphereColors.prussianBlue.withValues(alpha: 0.5),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(
                color: SecureSphereColors.paleSlate.withValues(alpha: 0.2),
              ),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(
                color: SecureSphereColors.pacificBlue,
                width: 1.5,
              ),
            ),
            suffixIcon: _isKeywordEmpty
                ? null
                : IconButton(
              icon: const Icon(
                Icons.clear,
                color: SecureSphereColors.paleSlate,
              ),
              onPressed: _clearInput,
            ),
          ),
        ),
      ],
    );
  }
}