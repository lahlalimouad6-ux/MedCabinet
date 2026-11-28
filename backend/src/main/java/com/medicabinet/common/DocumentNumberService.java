package com.medicabinet.common;

import java.time.Clock;
import java.time.Year;
import lombok.RequiredArgsConstructor;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

/**
 * Attribue des numéros de documents uniques et séquentiels, même sous accès concurrent :
 * la ligne du compteur est verrouillée (SELECT ... FOR UPDATE) jusqu'à la fin de la transaction.
 */
@Service
@RequiredArgsConstructor
public class DocumentNumberService {

    public enum DocumentType {
        INVOICE("FAC"),
        PRESCRIPTION("ORD");

        private final String prefix;

        DocumentType(String prefix) {
            this.prefix = prefix;
        }
    }

    private final DocumentSequenceRepository repository;
    private final Clock clock;

    @Transactional(propagation = Propagation.MANDATORY)
    public String next(DocumentType type) {
        int year = Year.now(clock).getValue();
        DocumentSequence.Key key = new DocumentSequence.Key(type.name(), year);
        DocumentSequence sequence = repository.findForUpdate(key).orElseGet(() -> createSequence(key));
        sequence.setLastValue(sequence.getLastValue() + 1);
        return "%s-%d-%06d".formatted(type.prefix, year, sequence.getLastValue());
    }

    private DocumentSequence createSequence(DocumentSequence.Key key) {
        try {
            repository.saveAndFlush(new DocumentSequence(key));
        } catch (DataIntegrityViolationException alreadyCreated) {
            // Une autre transaction vient de créer le compteur de l'année : on le relit.
        }
        return repository.findForUpdate(key).orElseThrow();
    }
}
