package com.medicabinet.invoice;

import jakarta.persistence.LockModeType;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.Collection;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface InvoiceRepository extends JpaRepository<Invoice, Long> {

    @EntityGraph(attributePaths = {"patient", "doctor", "doctor.user", "consultation"})
    Optional<Invoice> findWithDetailsById(Long id);

    /** Verrou pessimiste : empêche deux encaissements simultanés de dépasser le total. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select i from Invoice i where i.id = :id")
    Optional<Invoice> findByIdForUpdate(@Param("id") Long id);

    boolean existsByConsultationId(Long consultationId);

    @EntityGraph(attributePaths = {"patient", "doctor", "doctor.user"})
    @Query("""
            select i from Invoice i
            where (:patientId is null or i.patient.id = :patientId)
              and (:doctorId is null or i.doctor.id = :doctorId)
              and i.status in :statuses
              and (:from is null or i.invoiceDate >= :from)
              and (:to is null or i.invoiceDate <= :to)
            """)
    Page<Invoice> search(@Param("patientId") Long patientId, @Param("doctorId") Long doctorId,
                         @Param("statuses") Collection<InvoiceStatus> statuses,
                         @Param("from") LocalDate from, @Param("to") LocalDate to, Pageable pageable);

    long countByStatusIn(Collection<InvoiceStatus> statuses);

    long countByPatientIdAndStatusIn(Long patientId, Collection<InvoiceStatus> statuses);

    @Query("select coalesce(sum(i.totalAmount - i.paidAmount), 0) from Invoice i where i.status in :statuses")
    BigDecimal sumRemaining(@Param("statuses") Collection<InvoiceStatus> statuses);

    @Query("""
            select coalesce(sum(i.totalAmount - i.paidAmount), 0) from Invoice i
            where i.patient.id = :patientId and i.status in :statuses
            """)
    BigDecimal sumRemainingByPatient(@Param("patientId") Long patientId,
                                     @Param("statuses") Collection<InvoiceStatus> statuses);

    long countByPatientId(Long patientId);
}
