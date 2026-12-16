import { one, rows, requireCondition } from './db.mjs';

export const businessColumns = `b.id,b.name,b.mark,b.category,b.palette,b.description,b.address,b.contact,b.hours,
  b.cover,b.photos,b.discount,b.latitude,b.longitude,p.rate,p.minimum,p.expires_days AS "expiresDays"`;

export function editableBusinesses(pool, user) {
  return rows(pool, `SELECT e.role AS "staffRole", ${businessColumns} FROM business_employees e JOIN businesses b ON b.id=e.business_id
    JOIN loyalty_programs p ON p.business_id=b.id WHERE e.user_id=$1 ORDER BY b.name`, [user]);
}

export async function editBusiness(pool, user, id, fields) {
  const {name, description, address, contact, hours, cover, discount, latitude, longitude} = fields;
  for (const [value, limit] of [[name,100],[description,2000],[address,250],[contact,250],[hours,250]]) {
    requireCondition(typeof value === 'string' && value.trim().length > 0 && value.length <= limit,
      400, 'Заполните данные организации.');
  }
  let image;
  if (cover) { try { image = new URL(cover); } catch { /* Validated below. */ } }
  requireCondition(cover === null || (typeof cover === 'string' && cover.length <= 2048 &&
    image?.protocol === 'https:' && !image.username && !image.password), 400, 'Укажите HTTPS-ссылку на фото.');
  requireCondition(discount === null || (Number.isInteger(discount) && discount >= 1 && discount <= 100),
    400, 'Укажите целый процент скидки от 1 до 100.');
  requireCondition((latitude === null && longitude === null) ||
    (Number.isFinite(latitude) && Math.abs(latitude) <= 90 && Number.isFinite(longitude) && Math.abs(longitude) <= 180),
    400, 'Укажите обе координаты.');
  const result = await one(pool, `UPDATE businesses b SET name=$3,description=$4,address=$5,contact=$6,
    hours=$7,cover=$8,discount=$9,latitude=$10,longitude=$11 WHERE b.id=$1 AND (b.discount IS NULL) = ($9::integer IS NULL) AND EXISTS
    (SELECT 1 FROM business_employees e WHERE e.business_id=b.id AND e.user_id=$2 AND e.role='owner') RETURNING b.id`,
    [id,user,name.trim(),description.trim(),address.trim(),contact.trim(),hours.trim(),cover,discount,latitude,longitude]);
  requireCondition(result, 403, 'Проверьте права владельца. Смена типа программы недоступна.');
}
