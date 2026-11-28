import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_call.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/page_result.dart';
import 'invoice_models.dart';

class InvoiceRepository {
  InvoiceRepository(this._dio);

  final Dio _dio;

  Future<PageResult<Invoice>> search({int? patientId, InvoiceStatus? status, bool unpaidOnly = false, int page = 0, int size = 20}) =>
      _dio.getPage('/invoices', Invoice.fromJson, query: {
        'patientId': patientId,
        'status': status?.api,
        'unpaid': unpaidOnly,
        'page': page,
        'size': size,
        'sort': 'invoiceDate,desc',
      });

  Future<Invoice> get(int id) async => Invoice.fromJson(await _dio.getJson('/invoices/$id'));

  Future<Invoice> create({int? consultationId, int? patientId, int? doctorId, double? totalAmount, String? description}) async =>
      Invoice.fromJson(await _dio.postJson('/invoices', {
        'consultationId': consultationId,
        'patientId': patientId,
        'doctorId': doctorId,
        'totalAmount': totalAmount,
        'description': description,
      }));

  Future<Invoice> update(int id, double totalAmount, String? description) async =>
      Invoice.fromJson(await _dio.putJson('/invoices/$id', {'totalAmount': totalAmount, 'description': description}));

  Future<Invoice> addPayment(int id, {required double amount, required PaymentMethod method, String? reference}) async =>
      Invoice.fromJson(await _dio.postJson('/invoices/$id/payments', {
        'amount': amount,
        'method': method.api,
        'reference': reference,
      }));
}

final invoiceRepositoryProvider = Provider<InvoiceRepository>((ref) => InvoiceRepository(ref.watch(dioProvider)));

final invoiceProvider = FutureProvider.autoDispose.family<Invoice, int>(
    (ref, id) => ref.watch(invoiceRepositoryProvider).get(id));
