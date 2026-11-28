package com.medicabinet.appointment;

import java.time.LocalDateTime;
import java.util.Collection;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface AppointmentRepository extends JpaRepository<Appointment, Long> {

    @EntityGraph(attributePaths = {"patient", "doctor", "doctor.user"})
    Optional<Appointment> findWithDetailsById(Long id);

    /**
     * Règle RDV-1 : rendez-vous actifs du médecin qui chevauchent [start, end[.
     * Deux intervalles se chevauchent si start1 < end2 ET end1 > start2.
     */
    @Query("""
            select count(a) > 0 from Appointment a
            where a.doctor.id = :doctorId
              and a.status in :statuses
              and a.startAt < :end and a.endAt > :start
              and (:excludeId is null or a.id <> :excludeId)
            """)
    boolean existsDoctorOverlap(@Param("doctorId") Long doctorId, @Param("start") LocalDateTime start,
                                @Param("end") LocalDateTime end,
                                @Param("statuses") Collection<AppointmentStatus> statuses,
                                @Param("excludeId") Long excludeId);

    /** Règle RDV-2 : rendez-vous actifs du patient qui chevauchent [start, end[. */
    @Query("""
            select count(a) > 0 from Appointment a
            where a.patient.id = :patientId
              and a.status in :statuses
              and a.startAt < :end and a.endAt > :start
              and (:excludeId is null or a.id <> :excludeId)
            """)
    boolean existsPatientOverlap(@Param("patientId") Long patientId, @Param("start") LocalDateTime start,
                                 @Param("end") LocalDateTime end,
                                 @Param("statuses") Collection<AppointmentStatus> statuses,
                                 @Param("excludeId") Long excludeId);

    @Query("""
            select a from Appointment a
            where a.doctor.id = :doctorId and a.status in :statuses
              and a.startAt < :end and a.endAt > :start
            order by a.startAt
            """)
    List<Appointment> findDoctorAppointmentsBetween(@Param("doctorId") Long doctorId,
                                                    @Param("start") LocalDateTime start,
                                                    @Param("end") LocalDateTime end,
                                                    @Param("statuses") Collection<AppointmentStatus> statuses);

    @EntityGraph(attributePaths = {"patient", "doctor", "doctor.user"})
    @Query("""
            select a from Appointment a
            where (:doctorId is null or a.doctor.id = :doctorId)
              and (:patientId is null or a.patient.id = :patientId)
              and (:status is null or a.status = :status)
              and (:from is null or a.startAt >= :from)
              and (:to is null or a.startAt < :to)
            """)
    Page<Appointment> search(@Param("doctorId") Long doctorId, @Param("patientId") Long patientId,
                             @Param("status") AppointmentStatus status, @Param("from") LocalDateTime from,
                             @Param("to") LocalDateTime to, Pageable pageable);

    boolean existsByDoctorIdAndPatientId(Long doctorId, Long patientId);

    /** Rendez-vous confirmés d'une période : utilisé par la tâche des rappels. */
    @EntityGraph(attributePaths = {"patient", "patient.user", "doctor", "doctor.user"})
    List<Appointment> findByStatusAndStartAtGreaterThanEqualAndStartAtLessThan(
            AppointmentStatus status, LocalDateTime from, LocalDateTime to);

    long countByStartAtGreaterThanEqualAndStartAtLessThanAndStatusIn(
            LocalDateTime from, LocalDateTime to, Collection<AppointmentStatus> statuses);

    long countByDoctorIdAndStartAtGreaterThanEqualAndStartAtLessThanAndStatusIn(
            Long doctorId, LocalDateTime from, LocalDateTime to, Collection<AppointmentStatus> statuses);

    long countByStatusAndStartAtGreaterThanEqual(AppointmentStatus status, LocalDateTime from);

    long countByPatientId(Long patientId);

    @EntityGraph(attributePaths = {"patient", "doctor", "doctor.user"})
    Optional<Appointment> findFirstByPatientIdAndStatusInAndStartAtGreaterThanEqualOrderByStartAtAsc(
            Long patientId, Collection<AppointmentStatus> statuses, LocalDateTime from);

    @EntityGraph(attributePaths = {"patient", "doctor", "doctor.user"})
    List<Appointment> findByDoctorIdAndStartAtGreaterThanEqualAndStartAtLessThanOrderByStartAtAsc(
            Long doctorId, LocalDateTime from, LocalDateTime to);

    @Query("""
            select extract(month from a.startAt), count(a) from Appointment a
            where a.startAt >= :from and a.startAt < :to
              and (:doctorId is null or a.doctor.id = :doctorId)
            group by extract(month from a.startAt)
            """)
    List<Object[]> countByMonth(@Param("from") LocalDateTime from, @Param("to") LocalDateTime to,
                                @Param("doctorId") Long doctorId);
}
