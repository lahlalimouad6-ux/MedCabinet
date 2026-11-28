package com.medicabinet.invoice;

import com.medicabinet.common.PageResponse;
import com.medicabinet.invoice.dto.InvoiceDtos.InvoiceCreateRequest;
import com.medicabinet.invoice.dto.InvoiceDtos.InvoiceResponse;
import com.medicabinet.invoice.dto.InvoiceDtos.InvoiceUpdateRequest;
import com.medicabinet.invoice.dto.InvoiceDtos.PaymentRequest;
import com.medicabinet.invoice.dto.InvoiceDtos.PaymentResponse;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import java.time.LocalDate;
import java.util.List;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Pageable;
import org.springframework.data.domain.Sort;
import org.springframework.data.web.PageableDefault;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestController;

@Tag(name = "Factures", description = "Facturation et paiements (MAD)")
@RestController
@RequestMapping("/api/invoices")
@RequiredArgsConstructor
public class InvoiceController {

    private final InvoiceService service;

    @Operation(summary = "Rechercher des factures (unpaid=true : impayées et partiellement payées)")
    @GetMapping
    public PageResponse<InvoiceResponse> search(
            @RequestParam(required = false) Long patientId,
            @RequestParam(required = false) InvoiceStatus status,
            @RequestParam(defaultValue = "false") boolean unpaid,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @PageableDefault(size = 20, sort = "invoiceDate", direction = Sort.Direction.DESC) Pageable pageable) {
        return service.search(patientId, status, unpaid, from, to, pageable);
    }

    @Operation(summary = "Détail d'une facture avec ses paiements (données pour le PDF)")
    @GetMapping("/{id}")
    public InvoiceResponse get(@PathVariable Long id) {
        return service.get(id);
    }

    @Operation(summary = "Créer une facture (ADMIN, SECRETARY)")
    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAnyRole('ADMIN','SECRETARY')")
    public InvoiceResponse create(@Valid @RequestBody InvoiceCreateRequest request) {
        return service.create(request);
    }

    @Operation(summary = "Modifier une facture (montant figé après le premier paiement)")
    @PutMapping("/{id}")
    @PreAuthorize("hasAnyRole('ADMIN','SECRETARY')")
    public InvoiceResponse update(@PathVariable Long id, @Valid @RequestBody InvoiceUpdateRequest request) {
        return service.update(id, request);
    }

    @Operation(summary = "Historique des paiements d'une facture")
    @GetMapping("/{id}/payments")
    public List<PaymentResponse> payments(@PathVariable Long id) {
        return service.listPayments(id);
    }

    @Operation(summary = "Enregistrer un paiement (ADMIN, SECRETARY)")
    @PostMapping("/{id}/payments")
    @ResponseStatus(HttpStatus.CREATED)
    @PreAuthorize("hasAnyRole('ADMIN','SECRETARY')")
    public InvoiceResponse addPayment(@PathVariable Long id, @Valid @RequestBody PaymentRequest request) {
        return service.addPayment(id, request);
    }
}
