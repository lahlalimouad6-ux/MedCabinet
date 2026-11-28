package com.medicabinet.doctor;

import com.medicabinet.common.BaseEntity;
import jakarta.persistence.Column;
import jakarta.persistence.Entity;
import jakarta.persistence.FetchType;
import jakarta.persistence.JoinColumn;
import jakarta.persistence.ManyToOne;
import jakarta.persistence.Table;
import java.time.LocalDateTime;
import java.time.LocalTime;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Plage horaire hebdomadaire récurrente (ex. lundi 09:00-12:00).
 * dayOfWeek suit la norme ISO : 1 = lundi ... 7 = dimanche.
 */
@Entity
@Table(name = "doctor_schedules")
@Getter
@Setter
@NoArgsConstructor
public class DoctorSchedule extends BaseEntity {

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "doctor_id", nullable = false)
    private Doctor doctor;

    @Column(name = "day_of_week", nullable = false)
    private Integer dayOfWeek;

    @Column(name = "start_time", nullable = false)
    private LocalTime startTime;

    @Column(name = "end_time", nullable = false)
    private LocalTime endTime;

    /** Vrai si l'intervalle [start, end[ est entièrement inclus dans cette plage (même jour). */
    public boolean covers(LocalDateTime start, LocalDateTime end) {
        return start.toLocalDate().equals(end.toLocalDate())
                && start.getDayOfWeek().getValue() == dayOfWeek
                && !start.toLocalTime().isBefore(startTime)
                && !end.toLocalTime().isAfter(endTime);
    }
}
