package com.medicabinet.prescription;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface PrescriptionRepository extends JpaRepository<Prescription, Long> {

    @EntityGraph(attributePaths = {"patient", "doctor", "doctor.user", "consultation", "items"})
    Optional<Prescription> findWithDetailsById(Long id);

    @EntityGraph(attributePaths = {"patient", "doctor", "doctor.user"})
    @Query("""
            select p from Prescription p
            where (:patientId is null or p.patient.id = :patientId)
              and (:doctorId is null or p.doctor.id = :doctorId)
              and (:consultationId is null or p.consultation.id = :consultationId)
              and p.status in :statuses
            """)
    Page<Prescription> search(@Param("patientId") Long patientId, @Param("doctorId") Long doctorId,
                              @Param("consultationId") Long consultationId,
                              @Param("statuses") Collection<PrescriptionStatus> statuses, Pageable pageable);

    @EntityGraph(attributePaths = {"doctor", "doctor.user"})
    List<Prescription> findTop3ByPatientIdAndStatusOrderByPrescriptionDateDescIdDesc(
            Long patientId, PrescriptionStatus status);
}
