package com.medicabinet.dashboard.dto;

import com.medicabinet.appointment.dto.AppointmentDtos.AppointmentResponse;
import com.medicabinet.consultation.dto.ConsultationDtos.ConsultationResponse;
import com.medicabinet.prescription.dto.PrescriptionDtos.PrescriptionSummary;
import java.math.BigDecimal;
import java.util.List;

/**
 * Indicateurs des tableaux de bord, calculés par des requêtes d'agrégation MySQL/MariaDB.
 */
public final class DashboardDtos {

    private DashboardDtos() {
    }

    /** Point mensuel des graphiques (month : 1 à 12). */
    public record MonthlyPoint(int month, long appointments, long consultations, BigDecimal revenue) {
    }

    public record AdminDashboard(long totalPatients, long totalDoctors, long totalSecretaries,
                                 long appointmentsToday, long pendingAppointments, long consultationsThisMonth,
                                 BigDecimal revenueThisMonth, BigDecimal revenueThisYear, long unpaidInvoices,
                                 BigDecimal unpaidAmount, List<MonthlyPoint> monthly) {
    }

    public record DoctorDashboard(long appointmentsToday, long patientsCount, long consultationsThisMonth,
                                  long consultationsTotal, List<AppointmentResponse> todaySchedule,
                                  List<ConsultationResponse> recentConsultations, List<MonthlyPoint> monthly) {
    }

    public record SecretaryDashboard(long appointmentsToday, long pendingAppointments, long newPatientsThisMonth,
                                     long unpaidInvoices, BigDecimal unpaidAmount,
                                     List<AppointmentResponse> todayAppointments) {
    }

    public record PatientDashboard(AppointmentResponse nextAppointment, long totalAppointments,
                                   List<PrescriptionSummary> latestPrescriptions, long totalInvoices,
                                   long unpaidInvoices, BigDecimal unpaidAmount) {
    }
}
