package com.medicabinet.payment;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface PaymentRepository extends JpaRepository<Payment, Long> {

    @EntityGraph(attributePaths = "receivedBy")
    List<Payment> findByInvoiceIdOrderByPaidAtAsc(Long invoiceId);

    @Query("""
            select coalesce(sum(p.amount), 0) from Payment p
            where p.paidAt >= :from and p.paidAt < :to
            """)
    BigDecimal sumBetween(@Param("from") LocalDateTime from, @Param("to") LocalDateTime to);

    @Query("""
            select coalesce(sum(p.amount), 0) from Payment p
            where p.invoice.doctor.id = :doctorId and p.paidAt >= :from and p.paidAt < :to
            """)
    BigDecimal sumBetweenForDoctor(@Param("doctorId") Long doctorId, @Param("from") LocalDateTime from,
                                   @Param("to") LocalDateTime to);

    @Query("""
            select extract(month from p.paidAt), sum(p.amount) from Payment p
            where p.paidAt >= :from and p.paidAt < :to
              and (:doctorId is null or p.invoice.doctor.id = :doctorId)
            group by extract(month from p.paidAt)
            """)
    List<Object[]> sumByMonth(@Param("from") LocalDateTime from, @Param("to") LocalDateTime to,
                              @Param("doctorId") Long doctorId);

    boolean existsByReceivedById(Long userId);
}
