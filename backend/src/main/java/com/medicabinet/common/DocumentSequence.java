package com.medicabinet.common;

import jakarta.persistence.Column;
import jakarta.persistence.Embeddable;
import jakarta.persistence.EmbeddedId;
import jakarta.persistence.Entity;
import jakarta.persistence.Table;
import java.io.Serializable;
import lombok.AccessLevel;
import lombok.AllArgsConstructor;
import lombok.EqualsAndHashCode;
import lombok.Getter;
import lombok.NoArgsConstructor;
import lombok.Setter;

/**
 * Compteur de numérotation par type de document et par année (ex. FAC-2026-000001).
 */
@Entity
@Table(name = "document_sequences")
@Getter
@Setter
@NoArgsConstructor(access = AccessLevel.PROTECTED)
public class DocumentSequence {

    @EmbeddedId
    private Key id;

    @Column(name = "last_value", nullable = false)
    private int lastValue;

    public DocumentSequence(Key id) {
        this.id = id;
        this.lastValue = 0;
    }

    @Embeddable
    @Getter
    @EqualsAndHashCode
    @NoArgsConstructor(access = AccessLevel.PROTECTED)
    @AllArgsConstructor
    public static class Key implements Serializable {
        @Column(name = "doc_type", length = 20)
        private String docType;

        @Column(name = "seq_year")
        private Integer year;
    }
}
