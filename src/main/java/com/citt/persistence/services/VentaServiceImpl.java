package com.citt.persistence.services;

import com.citt.exceptions.VentaNotFoundException;
import com.citt.persistence.entity.Venta;
import com.citt.persistence.repository.VentaRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.stereotype.Service;

import java.util.List;
import java.util.Objects;
import java.util.Optional;

@Service
public class VentaServiceImpl implements VentaService{

    private static final Logger log = LoggerFactory.getLogger(VentaServiceImpl.class);

    @Autowired
    private VentaRepository ventaRepository;

    @Override
    public List<Venta> findAllVentas() {
        return ventaRepository.findAll();
    }

    @Override
    public Venta saveVenta(Venta venta) {
        Venta guardada = ventaRepository.save(venta);
        log.info("Venta creada id={} valor={}", guardada.getIdVenta(), guardada.getValorCompra());
        return guardada;
    }

    @Override
    public Venta updateVenta(Long idVenta, Venta venta) throws VentaNotFoundException {
        Optional<Venta> optionalVenta = ventaRepository.findById(idVenta);

        if (optionalVenta.isPresent()) {
            Venta ventaDB = optionalVenta.get();

            if (Objects.nonNull(venta.getDireccionCompra()) && !venta.getDireccionCompra().trim().isEmpty()) {
                ventaDB.setDireccionCompra(venta.getDireccionCompra());
            }

            if (Objects.nonNull(venta.getValorCompra())) {
                ventaDB.setValorCompra(venta.getValorCompra());
            }

            if (Objects.nonNull(venta.getFechaCompra())) {
                ventaDB.setFechaCompra(venta.getFechaCompra());
            }

            if (Objects.nonNull(venta.getDespachoGenerado())) {
                ventaDB.setDespachoGenerado(venta.getDespachoGenerado());
            }

            // Guardar la venta actualizada en la BD
            log.info("Venta actualizada id={}", idVenta);
            return ventaRepository.save(ventaDB);
        } else {
            log.warn("Intento de actualizar una venta inexistente id={}", idVenta);
            throw new VentaNotFoundException("!No es posible actualizar! No existe venta con ID: " + idVenta);
        }
    }

    @Override
    public void deleteVenta(Long idVenta) throws VentaNotFoundException {
        Optional<Venta> venta = ventaRepository.findById(idVenta);
        if(!venta.isPresent()) {
            log.warn("Intento de eliminar una venta inexistente id={}", idVenta);
            throw new VentaNotFoundException("¡No es posible eliminar! No existe venta con el ID: " + idVenta);
        }else {
            ventaRepository.deleteById(idVenta);
            log.info("Venta eliminada id={}", idVenta);
        }
    }

    @Override
    public Venta findById(Long idVenta) throws VentaNotFoundException {
        Optional<Venta> venta = ventaRepository.findById(idVenta);
        if(!venta.isPresent()) {
            log.warn("Venta no encontrada id={}", idVenta);
            throw new VentaNotFoundException("Venta no encontrada con el ID: " + idVenta);
        }
        return venta.get();
    }
}
