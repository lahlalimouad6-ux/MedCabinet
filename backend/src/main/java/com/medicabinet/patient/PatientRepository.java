package com.medicabinet.patient;

import jakarta.persistence.LockModeType;
import java.time.LocalDateTime;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface PatientRepository extends JpaRepository<Patient, Long> {

    Optional<Patient> findByUserId(Long userId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select p from Patient p where p.id = :id")
    Optional<Patient> findByIdForUpdate(@Param("id") Long id);

    /**
     * Recherche multicritère. Si doctorId est fourni, limite aux patients ayant au moins un
     * rendez-vous ou une consultation avec ce médecin (cloisonnement des dossiers).
     */
    @Query("""
            select p from Patient p
            where (:archived is null
                   or (:archived = true and p.archivedAt is not null)
                   or (:archived = false and p.archivedAt is null))
              and (:gender is null or p.gender = :gender)
              and (:q is null
                   or lower(p.firstName) like lower(concat('%', :q, '%'))
                   or lower(p.lastName) like lower(concat('%', :q, '%'))
                   or lower(concat(p.firstName, ' ', p.lastName)) like lower(concat('%', :q, '%'))
                   or lower(concat(p.lastName, ' ', p.firstName)) like lower(concat('%', :q, '%'))
                   or p.phone like concat('%', :q, '%')
                   or lower(p.email) like lower(concat('%', :q, '%')))
              and (:doctorId is null
                   or exists (select 1 from Appointment a where a.patient = p and a.doctor.id = :doctorId)
                   or exists (select 1 from Consultation c where c.patient = p and c.doctor.id = :doctorId))
            """)
    Page<Patient> search(@Param("q") String q, @Param("gender") Gender gender,
                         @Param("archived") Boolean archived, @Param("doctorId") Long doctorId,
                         Pageable pageable);

    long countByArchivedAtIsNull();

    long countByCreatedAtGreaterThanEqual(LocalDateTime from);
}
