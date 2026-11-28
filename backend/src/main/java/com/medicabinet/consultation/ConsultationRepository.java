package com.medicabinet.consultation;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface ConsultationRepository extends JpaRepository<Consultation, Long> {

    @EntityGraph(attributePaths = {"patient", "doctor", "doctor.user", "appointment"})
    Optional<Consultation> findWithDetailsById(Long id);

    boolean existsByAppointmentId(Long appointmentId);

    @Query("select c.id from Consultation c where c.appointment.id = :appointmentId")
    Optional<Long> findIdByAppointmentId(@Param("appointmentId") Long appointmentId);

    boolean existsByDoctorIdAndPatientId(Long doctorId, Long patientId);

    @EntityGraph(attributePaths = {"patient", "doctor", "doctor.user"})
    @Query("""
            select c from Consultation c
            where (:patientId is null or c.patient.id = :patientId)
              and (:doctorId is null or c.doctor.id = :doctorId)
              and (:status is null or c.status = :status)
            """)
    Page<Consultation> search(@Param("patientId") Long patientId, @Param("doctorId") Long doctorId,
                              @Param("status") ConsultationStatus status, Pageable pageable);

    long countByDoctorId(Long doctorId);

    long countByConsultationDateGreaterThanEqualAndConsultationDateLessThan(LocalDateTime from, LocalDateTime to);

    long countByDoctorIdAndConsultationDateGreaterThanEqualAndConsultationDateLessThan(
            Long doctorId, LocalDateTime from, LocalDateTime to);

    @Query("select count(distinct c.patient.id) from Consultation c where c.doctor.id = :doctorId")
    long countDistinctPatientsByDoctor(@Param("doctorId") Long doctorId);

    @EntityGraph(attributePaths = {"patient", "doctor", "doctor.user"})
    List<Consultation> findTop5ByDoctorIdOrderByConsultationDateDesc(Long doctorId);

    @Query("""
            select extract(month from c.consultationDate), count(c) from Consultation c
            where c.consultationDate >= :from and c.consultationDate < :to
              and (:doctorId is null or c.doctor.id = :doctorId)
            group by extract(month from c.consultationDate)
            """)
    List<Object[]> countByMonth(@Param("from") LocalDateTime from, @Param("to") LocalDateTime to,
                                @Param("doctorId") Long doctorId);
}
