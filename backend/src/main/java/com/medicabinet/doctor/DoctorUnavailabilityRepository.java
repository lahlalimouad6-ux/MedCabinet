package com.medicabinet.doctor;

import java.time.LocalDateTime;
import java.util.List;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface DoctorUnavailabilityRepository extends JpaRepository<DoctorUnavailability, Long> {

    @Query("""
            select u from DoctorUnavailability u
            where u.doctor.id = :doctorId and u.endAt >= :from
            order by u.startAt
            """)
    List<DoctorUnavailability> findUpcoming(@Param("doctorId") Long doctorId, @Param("from") LocalDateTime from);

    /** Indisponibilités qui chevauchent [start, end[. */
    @Query("""
            select u from DoctorUnavailability u
            where u.doctor.id = :doctorId and u.startAt < :end and u.endAt > :start
            """)
    List<DoctorUnavailability> findOverlapping(@Param("doctorId") Long doctorId,
                                               @Param("start") LocalDateTime start,
                                               @Param("end") LocalDateTime end);
}
