package com.medicabinet.doctor;

import jakarta.persistence.LockModeType;
import java.util.List;
import java.util.Optional;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

public interface DoctorRepository extends JpaRepository<Doctor, Long> {

    @EntityGraph(attributePaths = "user")
    Optional<Doctor> findWithUserById(Long id);

    @EntityGraph(attributePaths = "user")
    Optional<Doctor> findByUserId(Long userId);

    boolean existsByLicenseNumberIgnoreCase(String licenseNumber);

    boolean existsByLicenseNumberIgnoreCaseAndIdNot(String licenseNumber, Long id);

    /**
     * Verrou pessimiste (SELECT ... FOR UPDATE) : sérialise les réservations d'un même médecin.
     */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select d from Doctor d where d.id = :id")
    Optional<Doctor> findByIdForUpdate(@Param("id") Long id);

    @EntityGraph(attributePaths = "user")
    @Query("""
            select d from Doctor d join d.user u
            where (:active is null or d.active = :active)
              and (:specialty is null or lower(d.specialty) = lower(:specialty))
              and (:q is null
                   or lower(u.firstName) like lower(concat('%', :q, '%'))
                   or lower(u.lastName) like lower(concat('%', :q, '%'))
                   or lower(d.specialty) like lower(concat('%', :q, '%')))
            """)
    Page<Doctor> search(@Param("active") Boolean active, @Param("specialty") String specialty,
                        @Param("q") String q, Pageable pageable);

    @Query("select distinct d.specialty from Doctor d where d.active = true order by d.specialty")
    List<String> findActiveSpecialties();

    long countByActiveTrue();
}
