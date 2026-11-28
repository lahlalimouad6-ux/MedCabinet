package com.medicabinet.doctor.dto;

import com.medicabinet.common.Validation;
import com.medicabinet.doctor.Doctor;
import com.medicabinet.doctor.DoctorSchedule;
import com.medicabinet.doctor.DoctorUnavailability;
import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.LocalTime;
import java.util.List;

public final class DoctorDtos {

    private DoctorDtos() {
    }

    public record DoctorCreateRequest(
            @NotBlank(message = "L'email est obligatoire.") @Email(message = "Adresse email invalide.")
            @Size(max = 150) String email,
            @NotBlank(message = "Le mot de passe est obligatoire.")
            @Pattern(regexp = Validation.PASSWORD, message = Validation.PASSWORD_MESSAGE) String password,
            @NotBlank(message = "Le prénom est obligatoire.") @Size(max = 80) String firstName,
            @NotBlank(message = "Le nom est obligatoire.") @Size(max = 80) String lastName,
            @NotBlank(message = "Le téléphone est obligatoire.")
            @Pattern(regexp = Validation.PHONE, message = Validation.PHONE_MESSAGE) String phone,
            @NotBlank(message = "La spécialité est obligatoire.") @Size(max = 100) String specialty,
            @NotBlank(message = "Le numéro professionnel est obligatoire.") @Size(max = 50) String licenseNumber,
            @NotNull(message = "La durée de consultation est obligatoire.")
            @Min(value = 5, message = "5 minutes minimum.") @Max(value = 240, message = "240 minutes maximum.")
            Integer consultationDurationMin,
            @NotNull(message = "Le tarif est obligatoire.")
            @DecimalMin(value = "0.00", message = "Le tarif ne peut pas être négatif.")
            @Digits(integer = 8, fraction = 2, message = "Montant invalide.") BigDecimal consultationFee) {
    }

    public record DoctorUpdateRequest(
            @NotBlank(message = "L'email est obligatoire.") @Email(message = "Adresse email invalide.")
            @Size(max = 150) String email,
            @NotBlank(message = "Le prénom est obligatoire.") @Size(max = 80) String firstName,
            @NotBlank(message = "Le nom est obligatoire.") @Size(max = 80) String lastName,
            @NotBlank(message = "Le téléphone est obligatoire.")
            @Pattern(regexp = Validation.PHONE, message = Validation.PHONE_MESSAGE) String phone,
            @NotBlank(message = "La spécialité est obligatoire.") @Size(max = 100) String specialty,
            @NotBlank(message = "Le numéro professionnel est obligatoire.") @Size(max = 50) String licenseNumber,
            @NotNull @Min(value = 5, message = "5 minutes minimum.") @Max(value = 240, message = "240 minutes maximum.")
            Integer consultationDurationMin,
            @NotNull @DecimalMin(value = "0.00", message = "Le tarif ne peut pas être négatif.")
            @Digits(integer = 8, fraction = 2, message = "Montant invalide.") BigDecimal consultationFee,
            @NotNull(message = "Le statut actif est obligatoire.") Boolean active) {
    }

    public record DoctorResponse(Long id, Long userId, String firstName, String lastName, String fullName,
                                 String email, String phone, String specialty, String licenseNumber,
                                 Integer consultationDurationMin, BigDecimal consultationFee, boolean active,
                                 List<ScheduleItem> schedules) {

        public static DoctorResponse from(Doctor d, List<DoctorSchedule> schedules) {
            return new DoctorResponse(d.getId(), d.getUser().getId(), d.getUser().getFirstName(),
                    d.getUser().getLastName(), d.getFullName(), d.getUser().getEmail(), d.getUser().getPhone(),
                    d.getSpecialty(), d.getLicenseNumber(), d.getConsultationDurationMin(), d.getConsultationFee(),
                    d.isActive(), schedules == null ? null : schedules.stream().map(ScheduleItem::from).toList());
        }
    }

    /** Plage horaire. dayOfWeek : 1 = lundi ... 7 = dimanche. */
    public record ScheduleItem(
            @NotNull(message = "Le jour est obligatoire.")
            @Min(value = 1, message = "Jour invalide (1 = lundi).") @Max(value = 7, message = "Jour invalide (7 = dimanche).")
            Integer dayOfWeek,
            @NotNull(message = "L'heure de début est obligatoire.") LocalTime startTime,
            @NotNull(message = "L'heure de fin est obligatoire.") LocalTime endTime) {

        public static ScheduleItem from(DoctorSchedule s) {
            return new ScheduleItem(s.getDayOfWeek(), s.getStartTime(), s.getEndTime());
        }
    }

    public record ScheduleRequest(
            @NotNull(message = "La liste des plages est obligatoire.")
            @Size(max = 28, message = "28 plages maximum.") List<@Valid ScheduleItem> schedules) {
    }

    public record UnavailabilityRequest(
            @NotNull(message = "Le début est obligatoire.") LocalDateTime startAt,
            @NotNull(message = "La fin est obligatoire.") LocalDateTime endAt,
            @Size(max = 255) String reason) {
    }

    public record UnavailabilityResponse(Long id, LocalDateTime startAt, LocalDateTime endAt, String reason) {

        public static UnavailabilityResponse from(DoctorUnavailability u) {
            return new UnavailabilityResponse(u.getId(), u.getStartAt(), u.getEndAt(), u.getReason());
        }
    }

    public record TimeSlot(LocalDateTime startAt, LocalDateTime endAt) {
    }

    public record AvailabilityResponse(Long doctorId, LocalDate date, int slotDurationMin, List<TimeSlot> slots) {
    }

    public record DoctorStatsResponse(Long doctorId, long appointmentsToday, long upcomingAppointments,
                                      long patientsCount, long consultationsTotal, long consultationsThisMonth,
                                      BigDecimal revenueThisMonth) {
    }
}
